#pragma once

#include <FFGLSDK.h>

namespace cogwheel
{
/**
    The GL state this plugin changes, captured so it can be put back.

    Lifted from `resolume-scopes`' `Scopes.cpp` unchanged, because the
    requirement is unchanged: FFGL requires the context to be returned in a
    default state, and Resolume renders the rest of the composition with
    whatever it finds. A plugin that leaves additive blending on is a plugin
    that makes the *next* effect in the chain look broken, which is where the
    bug report will come from.

    `ScopedGLState` is the only addition. The renderer has several early
    returns -- a buffer that would not allocate, a shader that did not compile,
    a sample count of one -- and every one of them has to put the state back.
    Doing that by hand at each `return` is how one of them ends up missing it.
*/
struct SavedGLState
{
	/// The texture units this plugin binds anything on: the sheet pass uses
	/// three, every other pass unit 0. A host's binding on any of them is put
	/// back, not cleared to 0 the way every ffglex::Scoped* binding leaves it.
	static constexpr int kUnits = 3;

	GLint viewport[ 4 ];
	GLboolean blend;
	GLint blendSrcRGB;
	GLint blendDstRGB;
	GLint blendSrcAlpha;
	GLint blendDstAlpha;
	GLboolean programPointSize;

	// Everything below went unrestored until 2026-11-28, and each is a thing the
	// fleet has shipped a bug through: the SDK's Scoped* helpers unbind to 0 on
	// the way out instead of reverting, and PaperBuffer::ClearTo sets the clear
	// colour. A host that clears or draws with what it last set then gets ours.
	// `cgtest --glstate` checks every one against a host state that is not 0.
	GLfloat clearColour[ 4 ];
	GLint activeTexture;
	GLint textures[ kUnits ];
	GLint program;
	GLint vertexArray;
	GLint arrayBuffer;
	GLint drawFramebuffer;
	GLint readFramebuffer;

	void Capture()
	{
		glGetIntegerv( GL_VIEWPORT, viewport );
		blend = glIsEnabled( GL_BLEND );
		glGetIntegerv( GL_BLEND_SRC_RGB, &blendSrcRGB );
		glGetIntegerv( GL_BLEND_DST_RGB, &blendDstRGB );
		glGetIntegerv( GL_BLEND_SRC_ALPHA, &blendSrcAlpha );
		glGetIntegerv( GL_BLEND_DST_ALPHA, &blendDstAlpha );
		programPointSize = glIsEnabled( GL_PROGRAM_POINT_SIZE );

		glGetFloatv( GL_COLOR_CLEAR_VALUE, clearColour );
		glGetIntegerv( GL_ACTIVE_TEXTURE, &activeTexture );
		for( int unit = 0; unit < kUnits; ++unit )
		{
			glActiveTexture( static_cast< GLenum >( GL_TEXTURE0 + unit ) );
			glGetIntegerv( GL_TEXTURE_BINDING_2D, &textures[ unit ] );
		}
		glActiveTexture( static_cast< GLenum >( activeTexture ) );
		glGetIntegerv( GL_CURRENT_PROGRAM, &program );
		glGetIntegerv( GL_VERTEX_ARRAY_BINDING, &vertexArray );
		glGetIntegerv( GL_ARRAY_BUFFER_BINDING, &arrayBuffer );
		glGetIntegerv( GL_DRAW_FRAMEBUFFER_BINDING, &drawFramebuffer );
		glGetIntegerv( GL_READ_FRAMEBUFFER_BINDING, &readFramebuffer );
	}

	void Restore() const
	{
		glViewport( viewport[ 0 ], viewport[ 1 ], viewport[ 2 ], viewport[ 3 ] );
		glBlendFuncSeparate( blendSrcRGB, blendDstRGB, blendSrcAlpha, blendDstAlpha );
		if( blend )
			glEnable( GL_BLEND );
		else
			glDisable( GL_BLEND );
		if( programPointSize )
			glEnable( GL_PROGRAM_POINT_SIZE );
		else
			glDisable( GL_PROGRAM_POINT_SIZE );

		glClearColor( clearColour[ 0 ], clearColour[ 1 ], clearColour[ 2 ], clearColour[ 3 ] );
		for( int unit = 0; unit < kUnits; ++unit )
		{
			glActiveTexture( static_cast< GLenum >( GL_TEXTURE0 + unit ) );
			glBindTexture( GL_TEXTURE_2D, static_cast< GLuint >( textures[ unit ] ) );
		}
		glActiveTexture( static_cast< GLenum >( activeTexture ) );
		glUseProgram( static_cast< GLuint >( program ) );
		glBindVertexArray( static_cast< GLuint >( vertexArray ) );
		glBindBuffer( GL_ARRAY_BUFFER, static_cast< GLuint >( arrayBuffer ) );
		glBindFramebuffer( GL_DRAW_FRAMEBUFFER, static_cast< GLuint >( drawFramebuffer ) );
		glBindFramebuffer( GL_READ_FRAMEBUFFER, static_cast< GLuint >( readFramebuffer ) );
	}
};

/// Capture on the way in, restore on the way out, whichever way out it is.
struct ScopedGLState
{
	SavedGLState saved;

	ScopedGLState()
	{
		saved.Capture();
	}
	~ScopedGLState()
	{
		saved.Restore();
	}

	ScopedGLState( const ScopedGLState& ) = delete;
	ScopedGLState& operator=( const ScopedGLState& ) = delete;
};

/// Additive. Everything drawn into the paper buffer uses this, so a stroke
/// crossing another darkens rather than replacing it -- which is the whole
/// point of accumulating absorption instead of writing a colour.
inline void setAdditiveBlend()
{
	glEnable( GL_BLEND );
	glBlendFunc( GL_ONE, GL_ONE );
}

/// A multiply in place: dst = src * dst. What the fade pass is drawn with, and
/// the reason the sheet is one buffer rather than a ping-pong pair. GL_ZERO for
/// the source factor discards the fragment's own colour except as the
/// multiplier, which is exactly the arithmetic wanted.
inline void setMultiplyBlend()
{
	glEnable( GL_BLEND );
	glBlendFunc( GL_ZERO, GL_SRC_COLOR );
}

/// Premultiplied "over", for putting a finished image onto the output -- and
/// for the ink pass, where a fragment's alpha is how much of what was under it
/// the new ink hides. A transparent pen writes alpha 0 and this is then the
/// plain additive pass it always was.
inline void setOverBlend()
{
	glEnable( GL_BLEND );
	glBlendFunc( GL_ONE, GL_ONE_MINUS_SRC_ALPHA );
}

/// Premultiplied "under": the source goes BEHIND what is already there,
/// dst = dst + src * ( 1 - dst.a ). For folding the settled sheet back under
/// the figure in progress, which is the one direction "over" gets wrong.
inline void setUnderBlend()
{
	glEnable( GL_BLEND );
	glBlendFunc( GL_ONE_MINUS_DST_ALPHA, GL_ONE );
}

} // namespace cogwheel
