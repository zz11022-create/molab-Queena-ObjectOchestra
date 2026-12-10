# Demo assets — 2026-12-07

Keys, book and spoon images are AI-generated photorealistic transparent cutouts, created for Knickknack using OpenAI image generation. They are not documentary photographs. Cup artwork is unchanged.

## Recorded sound sources

All three recordings are by Joseph SARDIN / BigSoundBank, published under CC0 (public-domain equivalent), verified on each source page. Commercial use, modification and redistribution are permitted.

- `demo_keys.wav`: [Key placed on wooden table #0087](https://bigsoundbank.com/key-placed-on-wooden-table-s0087.html)
- `demo_book.wav`: [Closed book #1, #1410](https://bigsoundbank.com/closed-book-1-s1410.html)
- `demo_spoon.wav`: [Teaspoon placed on a plate #1194](https://bigsoundbank.com/teaspoon-placed-on-a-plate-s1194.html)

Source downloads: `https://bigsoundbank.com/UPLOAD/mp3/{number}.mp3`.
Converted with Apple afconvert to mono 16-bit PCM WAV; extracted one gesture, removed DC offset, normalized peak to -6 dBFS and applied 3 ms / 55 ms edge fades. No synthetic oscillator layer or reverb was added.

Cup sound remains unchanged. `demo_paper.wav` preserves the previous paper sound: the starter's folded paper formerly shared `demo_book.wav`. The bundled resolver handles old saved projects without modifying user recordings.

## Exact excerpts (seconds)

```json
[
  {
    "asset": "keys",
    "source": "0087",
    "start": 0.12,
    "end": 1.05,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  },
  {
    "asset": "spoon",
    "source": "1194",
    "start": 10.4,
    "end": 11.4,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  },
  {
    "asset": "book",
    "source": "1410",
    "start": 0.34,
    "end": 1.15,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  }
]
```
