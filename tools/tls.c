// See data/c/tls/tls.h. tools/native.sh makes libtls.so of this and Mbed TLS.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "mbedtls/ctr_drbg.h"
#include "mbedtls/entropy.h"
#include "mbedtls/error.h"
#include "mbedtls/ssl.h"
#include "mbedtls/x509_crt.h"
#include "psa/crypto.h"

#pragma GCC visibility push(default)
#include "tls.h"
#pragma GCC visibility pop

#define MOST (1 << 30)

struct tls_trust {
	mbedtls_x509_crt certificates;
	int users; // its own handle, and each session
};

struct bytes {
	unsigned char *at;
	size_t from, to, size;
};

struct tls_session {
	tls_trust *trust;
	mbedtls_entropy_context entropy;
	mbedtls_ctr_drbg_context random;
	mbedtls_ssl_config config;
	mbedtls_ssl_context ssl;
	struct bytes in, out;
	int failed; // the first failure, which all after it repeat
	char why[400];
};

const char *tls_version(void) {
	return "tls-1";
}

static int add(struct bytes *b, const unsigned char *from, size_t length) {
	if (b->from == b->to)
		b->from = b->to = 0;
	if (b->size - b->to < length) {
		size_t used = b->to - b->from;
		if (length > MOST || used > MOST)
			return -1;
		if (b->from) {
			memmove(b->at, b->at + b->from, used);
			b->from = 0;
			b->to = used;
		}
		if (b->size - used < length) {
			size_t size = (used + length) * 2;
			unsigned char *larger = realloc(b->at, size);
			if (!larger)
				return -1;
			b->at = larger;
			b->size = size;
		}
	}
	if (length)
		memcpy(b->at + b->to, from, length);
	b->to += length;
	return 0;
}

static int take(struct bytes *b, unsigned char *to, size_t size) {
	size_t length = b->to - b->from;
	if (length > size)
		length = size;
	if (length > MOST)
		length = MOST;
	if (length)
		memcpy(to, b->at + b->from, length);
	b->from += length;
	return (int)length;
}

static int sending(void *context, const unsigned char *from, size_t length) {
	tls_session *session = context;
	if (length > MOST)
		length = MOST;
	return add(&session->out, from, length) ? MBEDTLS_ERR_SSL_ALLOC_FAILED : (int)length;
}

static int receiving(void *context, unsigned char *to, size_t size) {
	tls_session *session = context;
	int length = take(&session->in, to, size);
	return length ? length : MBEDTLS_ERR_SSL_WANT_READ;
}

static int fail(tls_session *session, int code) {
	unsigned flags = mbedtls_ssl_get_verify_result(&session->ssl);
	session->failed = code < -1 ? code : -2;
	if (code == MBEDTLS_ERR_X509_CERT_VERIFY_FAILED && flags != (unsigned)-1) {
		int length = mbedtls_x509_crt_verify_info(session->why, sizeof session->why, "", flags);
		while (length > 0 && session->why[length - 1] == '\n')
			session->why[--length] = 0;
	} else {
		mbedtls_strerror(code, session->why, sizeof session->why);
	}
	return session->failed;
}

static void leave(tls_trust *trust) {
	if (--trust->users)
		return;
	mbedtls_x509_crt_free(&trust->certificates);
	free(trust);
}

tls_trust *tls_trust_these(const unsigned char *pem, size_t length) {
	tls_trust *trust = calloc(1, sizeof *trust);
	// It wants a 0 at the end, which counts.
	unsigned char *text = length < MOST ? malloc(length + 1) : NULL;
	if (!trust || !text) {
		free(trust);
		free(text);
		return NULL;
	}
	if (length)
		memcpy(text, pem, length);
	text[length] = 0;
	trust->users = 1;
	mbedtls_x509_crt_init(&trust->certificates);
	int result = psa_crypto_init() ? -1 : mbedtls_x509_crt_parse(&trust->certificates, text, length + 1);
	free(text);
	if (result < 0 || !trust->certificates.version) {
		leave(trust);
		return NULL;
	}
	return trust;
}

void tls_forget(tls_trust *trust) {
	leave(trust);
}

tls_session *tls_open(tls_trust *trust, const char *host) {
	tls_session *session = calloc(1, sizeof *session);
	if (!session)
		return NULL;
	session->trust = trust;
	trust->users++;
	mbedtls_entropy_init(&session->entropy);
	mbedtls_ctr_drbg_init(&session->random);
	mbedtls_ssl_config_init(&session->config);
	mbedtls_ssl_init(&session->ssl);
	if (mbedtls_ctr_drbg_seed(&session->random, mbedtls_entropy_func, &session->entropy, NULL, 0) ||
	    mbedtls_ssl_config_defaults(&session->config, MBEDTLS_SSL_IS_CLIENT, MBEDTLS_SSL_TRANSPORT_STREAM, MBEDTLS_SSL_PRESET_DEFAULT))
		goto failed;
	mbedtls_ssl_conf_rng(&session->config, mbedtls_ctr_drbg_random, &session->random);
	mbedtls_ssl_conf_authmode(&session->config, MBEDTLS_SSL_VERIFY_REQUIRED);
	mbedtls_ssl_conf_ca_chain(&session->config, &trust->certificates, NULL);
	if (mbedtls_ssl_setup(&session->ssl, &session->config) || mbedtls_ssl_set_hostname(&session->ssl, host))
		goto failed;
	mbedtls_ssl_set_bio(&session->ssl, session, sending, receiving, NULL);
	int result = mbedtls_ssl_handshake(&session->ssl);
	if (result && result != MBEDTLS_ERR_SSL_WANT_READ)
		fail(session, result);
	return session;
failed:
	tls_close(session);
	return NULL;
}

void tls_close(tls_session *session) {
	mbedtls_ssl_free(&session->ssl);
	mbedtls_ssl_config_free(&session->config);
	mbedtls_ctr_drbg_free(&session->random);
	mbedtls_entropy_free(&session->entropy);
	if (session->in.at)
		mbedtls_platform_zeroize(session->in.at, session->in.size);
	free(session->in.at);
	free(session->out.at);
	leave(session->trust);
	free(session);
}

int tls_came(tls_session *session, const unsigned char *bytes, size_t length) {
	if (session->failed)
		return session->failed;
	if (add(&session->in, bytes, length))
		return fail(session, MBEDTLS_ERR_SSL_ALLOC_FAILED);
	if (!mbedtls_ssl_is_handshake_over(&session->ssl)) {
		int result = mbedtls_ssl_handshake(&session->ssl);
		if (result && result != MBEDTLS_ERR_SSL_WANT_READ)
			return fail(session, result);
	}
	return 0;
}

int tls_leaves(tls_session *session, unsigned char *room, size_t size) {
	return take(&session->out, room, size);
}

int tls_is_ready(tls_session *session) {
	return !session->failed && mbedtls_ssl_is_handshake_over(&session->ssl);
}

int tls_write(tls_session *session, const unsigned char *bytes, size_t length) {
	if (session->failed)
		return session->failed;
	if (!mbedtls_ssl_is_handshake_over(&session->ssl) || !length)
		return 0;
	int result = mbedtls_ssl_write(&session->ssl, bytes, length > MOST ? MOST : length);
	if (result == MBEDTLS_ERR_SSL_WANT_READ)
		return 0;
	return result < 0 ? fail(session, result) : result;
}

int tls_read(tls_session *session, unsigned char *room, size_t size) {
	if (session->failed)
		return session->failed;
	if (!mbedtls_ssl_is_handshake_over(&session->ssl) || !size)
		return 0;
	int result;
	// TLS 1.3 hands out tickets for the next session at any time. Nobody keeps them here.
	do
		result = mbedtls_ssl_read(&session->ssl, room, size > MOST ? MOST : size);
	while (result == MBEDTLS_ERR_SSL_RECEIVED_NEW_SESSION_TICKET);
	if (result == MBEDTLS_ERR_SSL_WANT_READ)
		return 0;
	if (!result || result == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY)
		return TLS_ENDED;
	return result < 0 ? fail(session, result) : result;
}

int tls_end(tls_session *session) {
	if (session->failed)
		return session->failed;
	return mbedtls_ssl_is_handshake_over(&session->ssl) && mbedtls_ssl_close_notify(&session->ssl) ? -2 : 0;
}

int tls_why(tls_session *session, unsigned char *room, size_t size) {
	size_t length = strlen(session->why);
	if (length > size)
		length = size;
	if (length)
		memcpy(room, session->why, length);
	return (int)length;
}
