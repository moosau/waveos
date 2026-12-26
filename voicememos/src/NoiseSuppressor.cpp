#include "NoiseSuppressor.h"

#include "rnnoise.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

namespace
{
constexpr double pi = 3.14159265358979323846;
constexpr double rate = 48000.0;

// A second-order filter, as the cookbook makes them (RBJ's Audio EQ Cookbook). Its state is
// kept between samples; the coefficients are fixed for a pass.
struct Biquad
{
    double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0;
    double z1 = 0, z2 = 0;

    double run(double x)
    {
        const double y = b0 * x + z1;
        z1 = b1 * x - a1 * y + z2;
        z2 = b2 * x - a2 * y;
        return y;
    }

    // Frequencies below pass for highPass; one band is taken out for notch.
    static Biquad highPass(double frequency, double q)
    {
        const double w = 2 * pi * frequency / rate;
        const double cosw = std::cos(w);
        const double alpha = std::sin(w) / (2 * q);
        const double a0 = 1 + alpha;
        Biquad f;
        f.b0 = (1 + cosw) / 2 / a0;
        f.b1 = -(1 + cosw) / a0;
        f.b2 = f.b0;
        f.a1 = -2 * cosw / a0;
        f.a2 = (1 - alpha) / a0;
        return f;
    }

    static Biquad notch(double frequency, double q)
    {
        const double w = 2 * pi * frequency / rate;
        const double cosw = std::cos(w);
        const double alpha = std::sin(w) / (2 * q);
        const double a0 = 1 + alpha;
        Biquad f;
        f.b0 = 1 / a0;
        f.b1 = -2 * cosw / a0;
        f.b2 = 1 / a0;
        f.a1 = -2 * cosw / a0;
        f.a2 = (1 - alpha) / a0;
        return f;
    }
};

// The power of a tone at a frequency in a run of samples, its peak squared over four: the
// Goertzel algorithm, the DFT at one frequency without the rest of the transform.
double tonePower(const qint16 *samples, qsizetype count, double frequency)
{
    const double w = 2 * pi * frequency / rate;
    const double c = 2 * std::cos(w);
    double s1 = 0;
    double s2 = 0;
    for (qsizetype i = 0; i < count; ++i) {
        const double s0 = samples[i] + c * s1 - s2;
        s2 = s1;
        s1 = s0;
    }
    return (s1 * s1 + s2 * s2 - c * s1 * s2) / (double(count) * double(count));
}

// A tone's level in dBFS from its power in 16-bit samples.
double toneLevel(double power)
{
    return 10 * std::log10(std::max(power, 1e-20)) + 3.0103 - 20 * std::log10(32768.0);
}

// The strength of the mains hum in a recording, if it has any: 50 Hz in most of the world,
// 60 Hz in the Americas. A hum is a tone much narrower than the noise around it, so it is
// looked for at one frequency and beside it, and taken only where it stands out.
void removeHum(qint16 *samples, qsizetype frames, std::vector<Biquad> &filters)
{
    const qsizetype heard = std::min<qsizetype>(frames, qsizetype(rate * 20));
    if (heard < rate / 2) {
        return;
    }
    double fundamental = 0;
    double strongest = -200;
    for (const double frequency : {50.0, 60.0}) {
        const double power = tonePower(samples, heard, frequency);
        double beside = 0;
        for (const double offset : {-12.0, -9.0, -6.0, 6.0, 9.0, 12.0}) {
            beside += tonePower(samples, heard, frequency + offset);
        }
        beside /= 6;
        const double level = toneLevel(power);
        if (level > -58 && level - toneLevel(beside) > 8 && level > strongest) {
            strongest = level;
            fundamental = frequency;
        }
    }
    if (fundamental <= 0) {
        return;
    }
    // The high-pass takes the fundamental and much of the second harmonic; the notches take
    // out the rest of the harmonics that the voice can share, narrow enough not to thin it.
    for (int harmonic = 1; harmonic <= 4; ++harmonic) {
        const double frequency = fundamental * harmonic;
        if (frequency < 90) {
            continue;
        }
        filters.push_back(Biquad::notch(frequency, 30));
    }
}
}

QByteArray cleanVoiceRecording(QByteArray pcm)
{
    const qsizetype frames = pcm.size() / 2;
    if (frames <= 0) {
        return pcm;
    }
    auto *samples = reinterpret_cast<qint16 *>(pcm.data());

    // The rumble below the voice: the desk, the room, the fan's lowest whoosh. Two high-passes
    // in a row take it down twice as steeply as one.
    std::vector<Biquad> filters;
    filters.push_back(Biquad::highPass(78, 0.707));
    filters.push_back(Biquad::highPass(78, 0.707));
    removeHum(samples, frames, filters);
    for (qsizetype i = 0; i < frames; ++i) {
        double v = samples[i];
        for (Biquad &filter : filters) {
            v = filter.run(v);
        }
        samples[i] = qint16(std::clamp<long>(std::lround(v), -32768, 32767));
    }

    // RNNoise, a frame of 10 ms at a time. Its first frame out is the empty frame it starts
    // with, and each frame after that is the denoised one before it, so the frames are handed
    // over one ahead and the first result is dropped: the voice stays where it was recorded.
    constexpr int frame = 480;
    DenoiseState *state = rnnoise_create(nullptr);
    if (!state) {
        return pcm;
    }
    const qsizetype whole = (frames + frame - 1) / frame;
    float in[frame];
    float out[frame];
    for (qsizetype k = 0; k <= whole; ++k) {
        for (int i = 0; i < frame; ++i) {
            const qsizetype at = k * frame + i;
            in[i] = at < frames ? float(samples[at]) : 0.0f;
        }
        rnnoise_process_frame(state, out, in);
        if (k == 0) {
            continue;
        }
        const qsizetype start = (k - 1) * frame;
        const int count = int(std::min<qsizetype>(frame, frames - start));
        for (int i = 0; i < count; ++i) {
            samples[start + i] = qint16(std::clamp<long>(std::lround(out[i]), -32768, 32767));
        }
    }
    rnnoise_destroy(state);
    return pcm;
}
