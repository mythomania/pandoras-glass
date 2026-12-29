// Mistakes in Box2D 3.2.0 and Box3D 0.1.0 that end the program or worse. The claims in data/c/claims/ keep Lua away from
// them. Nobody has reported them. Each is a few calls that the documentation allows; run one at a time:
//
//   cc -std=gnu17 -g -fsanitize=address -DB3_ENABLE_ASSERT -DBOX=3 -I box3d-0.1.0/include data/tests/bind/box_mistakes.c box3d-0.1.0/src/*.c -lm
//   cc -std=gnu17 -g -fsanitize=address -DB2_ENABLE_ASSERT -DBOX=2 -I box2d-3.2.0/include data/tests/bind/box_mistakes.c box2d-3.2.0/src/*.c -lm
//   ./a.out <number of the case>
//
// It prints "nothing happened" if a case went well, so after an update of a library this says what is still so.
#include <stdio.h>
#include <stdlib.h>
#if BOX == 2
#include "box2d/box2d.h"

static b2BodyId ball( b2WorldId world, float x )
{
	b2BodyDef def = b2DefaultBodyDef();
	def.type = b2_dynamicBody;
	def.position.x = x;
	b2BodyId body = b2CreateBody( world, &def );
	b2ShapeDef shape = b2DefaultShapeDef();
	b2Circle circle = { { 0, 0 }, 0.5f };
	b2CreateCircleShape( body, &shape, &circle );
	return body;
}

int main( int count, char** arguments )
{
	int number = count > 1 ? atoi( arguments[1] ) : 0;
	setvbuf( stdout, NULL, _IONBF, 0 );
	b2WorldDef def = b2DefaultWorldDef();
	b2WorldId world = b2CreateWorld( &def );
	ball( world, 0 );
	ball( world, 10 );
	b2BodyId last = ball( world, 20 );
	b2World_Step( world, 1 / 60.0f, 4 );
	// In all three, src/solver_set.c:236 takes the body's index into the list of what moved, which is from an older step.
	if ( number == 1 )
	{
		b2Body_Disable( last );
		b2World_Step( world, 1 / 60.0f, 4 );
		b2Body_Enable( last );
	}
	else if ( number == 2 )
	{
		b2Body_SetType( last, b2_staticBody );
		b2World_Step( world, 1 / 60.0f, 4 );
		b2Body_SetType( last, b2_dynamicBody );
	}
	else if ( number == 3 )
	{
		int size = b2World_GetSnapshot( world, NULL, 0 );
		uint8_t* image = malloc( size );
		b2World_GetSnapshot( world, image, size );
		b2World_RestoreFromSnapshot( world, image, size );
	}
	b2Body_SetAwake( last, false );
	printf( "nothing happened\n" );
	return 0;
}
#else
#include "box3d/box3d.h"

static b3BodyId body_at( b3WorldId world, b3BodyType type, float x, float y )
{
	b3BodyDef def = b3DefaultBodyDef();
	def.type = type;
	def.position.x = x;
	def.position.y = y;
	return b3CreateBody( world, &def );
}

static void ball( b3BodyId body, bool events )
{
	b3ShapeDef def = b3DefaultShapeDef();
	def.enablePreSolveEvents = events;
	b3Sphere sphere = { { 0, 0, 0 }, 0.5f };
	b3CreateSphereShape( body, &def, &sphere );
}

int main( int count, char** arguments )
{
	int number = count > 1 ? atoi( arguments[1] ) : 0;
	setvbuf( stdout, NULL, _IONBF, 0 );
	b3WorldDef def = b3DefaultWorldDef();
	b3WorldId world = b3CreateWorld( &def );
	if ( number == 1 || number == 2 )
	{
		// As in Box2D: src/solver_set.c:206
		body_at( world, b3_dynamicBody, 0, 0 );
		ball( body_at( world, b3_dynamicBody, 10, 0 ), false );
		b3BodyId last = body_at( world, b3_dynamicBody, 20, 0 );
		ball( last, false );
		b3World_Step( world, 1 / 60.0f, 4 );
		number == 1 ? b3Body_Disable( last ) : b3Body_SetType( last, b3_staticBody );
		b3World_Step( world, 1 / 60.0f, 4 );
		number == 1 ? b3Body_Enable( last ) : b3Body_SetType( last, b3_dynamicBody );
		b3Body_SetAwake( last, false );
	}
	else if ( number == 3 )
	{
		// src/body.c, b3Body_SetType returns early and leaves the world locked: nothing can be made after that.
		b3BodyId ground = body_at( world, b3_staticBody, 0, 0 );
		b3ShapeDef shape = b3DefaultShapeDef();
		b3CreateHeightFieldShape( ground, &shape, b3CreateGrid( 4, 4, ( b3Vec3 ){ 1, 1, 1 }, false ) );
		b3Body_SetType( ground, b3_dynamicBody );
		if ( !b3Body_IsValid( body_at( world, b3_dynamicBody, 0, 5 ) ) )
		{
			printf( "the world is locked\n" );
			return 1;
		}
	}
	else if ( number == 4 )
	{
		// src/solver.c:448 calls the function for contacts before they are solved, which nobody has set.
		b3BodyId ground = body_at( world, b3_staticBody, 0, 0 );
		b3ShapeDef shape = b3DefaultShapeDef();
		shape.enablePreSolveEvents = true;
		b3BoxHull box = b3MakeBoxHull( 10, 0.05f, 10 );
		b3CreateHullShape( ground, &shape, &box.base );
		b3BodyId fast = body_at( world, b3_dynamicBody, 0, 3 );
		ball( fast, true );
		b3Body_SetLinearVelocity( fast, ( b3Vec3 ){ 0, -300, 0 } );
		for ( int step = 0; step < 10; ++step )
		{
			b3World_Step( world, 1 / 60.0f, 4 );
		}
	}
	else if ( number == 5 )
	{
		// A recording that wasn't stopped doesn't have the hulls that its first state names, which nothing checks.
		b3ShapeDef shape = b3DefaultShapeDef();
		b3BoxHull box = b3MakeBoxHull( 1, 1, 1 );
		b3CreateHullShape( body_at( world, b3_dynamicBody, 5, 0 ), &shape, &box.base );
		b3Recording* recording = b3CreateRecording( 0 );
		b3World_StartRecording( world, recording );
		b3World_Step( world, 1 / 60.0f, 4 );
		b3RecPlayer_Create( b3Recording_GetData( recording ), b3Recording_GetSize( recording ), 1 );
	}
	else if ( number == 6 )
	{
		// src/hull.c:1831: two of the points fall together, if one size is about 50 times another.
		b3CreateCone( 0.0570778f, 6.72388f, 0.05f, 13 );
	}
	else if ( number == 7 )
	{
		// A kinematic body with a joint to a static one
		b3BodyId one = body_at( world, b3_kinematicBody, 0, 0 );
		b3DistanceJointDef joint = b3DefaultDistanceJointDef();
		joint.base.bodyIdA = body_at( world, b3_staticBody, 2, 0 );
		joint.base.bodyIdB = one;
		joint.length = 2;
		b3CreateDistanceJoint( world, &joint );
		b3Body_Disable( one );
	}
	printf( "nothing happened\n" );
	return 0;
}
#endif
