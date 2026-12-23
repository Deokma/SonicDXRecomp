#!/usr/bin/env python3
"""Measure a Starlet audio probe WAV; nonzero samples don't prove correct playback."""
import argparse
from array import array
import json
import wave


def measure(path):
    with wave.open(str(path), "rb") as wav:
        if wav.getsampwidth() != 2 or wav.getnchannels() != 2:
            raise ValueError("expected signed 16-bit stereo PCM")
        rate = wav.getframerate()
        declared = wav.getnframes()
        frames = nonzero = left_peak = right_peak = 0
        first = last = None
        while raw := wav.readframes(8192):
            if len(raw) % 4:
                raise ValueError("partial stereo frame")
            samples = array("h")
            samples.frombytes(raw)
            for left, right in zip(samples[0::2], samples[1::2]):
                if left or right:
                    if first is None:
                        first = frames
                    last = frames
                    nonzero += 1
                    left_peak = max(left_peak, abs(left))
                    right_peak = max(right_peak, abs(right))
                frames += 1
        if frames != declared or not frames:
            raise ValueError("empty or incomplete probe, wait for the run to finish")
        return {
            "sample_rate_hz": rate,
            "frames": frames,
            "seconds": frames / rate,
            "nonzero_frames": nonzero,
            "first_nonzero_s": first / rate if first is not None else None,
            "last_nonzero_s": last / rate if last is not None else None,
            "peak_left": left_peak,
            "peak_right": right_peak,
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("wav", help="WAV written by STARLET_AUDIO_PROBE")
    args = parser.parse_args()
    try:
        print(json.dumps(measure(args.wav), indent=2))
    except (OSError, EOFError, wave.Error, ValueError) as exc:
        parser.exit(2, f"{args.wav}: {exc}\n")


if __name__ == "__main__":
    main()
