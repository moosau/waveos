#pragma once

#include <QByteArray>

// Takes the computer out of a voice recording: the rumble of the desk and the room, the hum
// of the mains, the fan, the air conditioning and the clatter of the keyboard, while the
// voice stays. RNNoise, Mozilla's denoiser for speech, does the heavy work; a high-pass and
// narrow notches before it take out the low rumble and the hum, and the samples after it are
// kept inside what a 16-bit file can hold.
//
// The recording must be 48 kHz mono signed 16-bit PCM, the only rate RNNoise works at. The
// buffer is cleaned in place and returned.
QByteArray cleanVoiceRecording(QByteArray pcm);
