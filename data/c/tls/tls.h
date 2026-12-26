// TLS 1.2 and 1.3 as a client, by Mbed TLS. It touches no socket and no file: what arrives is given to tls_came, and what has to be
// sent comes from tls_leaves. What fails gives a number below 0, and tls_why says it in words.
#include <stddef.h>

typedef struct tls_trust tls_trust;
typedef struct tls_session tls_session;

// "tls-1". Another number as soon as anything here changes.
const char *tls_version(void);

// Whom to believe who somebody is: certificates in PEM. Those that can't be read are left out; NULL if none is left.
tls_trust *tls_trust_these(const unsigned char *pem, size_t length);
// Sessions that were opened with it keep what they need of it.
void tls_forget(tls_trust *trust);

// host: whom the other side has to prove to be: a name, or an address as text. NULL if there is no memory, or it's no name.
tls_session *tls_open(tls_trust *trust, const char *host);
void tls_close(tls_session *session);

// Takes all of it, or fails.
int tls_came(tls_session *session, const unsigned char *bytes, size_t length);
// Writes what is to be sent now, as much of it as fits. Returns how many bytes, 0 if there are none. To be asked after each of the others.
int tls_leaves(tls_session *session, unsigned char *room, size_t size);

// Whether the two sides know each other: 1, or 0 for not yet.
int tls_is_ready(tls_session *session);
// Takes as many bytes as it says to send them; 0: not yet, as the two sides don't know each other yet.
int tls_write(tls_session *session, const unsigned char *bytes, size_t length);
// Writes what the other side said. Returns how many bytes, or 0 if there are none yet. TLS_ENDED: it said that this was all.
int tls_read(tls_session *session, unsigned char *room, size_t size);
// Tells the other side that this was all.
int tls_end(tls_session *session);

// Writes what went wrong last, as much of it as fits. Returns its length.
int tls_why(tls_session *session, unsigned char *room, size_t size);

#define TLS_ENDED (-1)
