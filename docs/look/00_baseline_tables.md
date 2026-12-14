### Performance (baseline)

| renderer | tier | weather | camera | draw calls | primitives | video MB | FPS | adapter |
|---|---|---|---|---|---|---|---|---|
| forward_plus | high | dry | CAM_FLOWERS | 42.0 | 60946.0 | 211.5 | 11.1 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | high | dry | CAM_GATE | 125.0 | 55588.0 | 211.5 | 10.0 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | high | dry | CAM_STREET | 309.0 | 122840.0 | 211.5 | 8.3 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | high | rain | CAM_FLOWERS | 54.0 | 90712.0 | 712.3 | 8.9 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | high | rain | CAM_GATE | 192.0 | 78744.0 | 712.3 | 8.3 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | high | rain | CAM_STREET | 394.0 | 148554.0 | 712.3 | 7.8 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | dry | CAM_FLOWERS | 39.0 | 52416.0 | 125.5 | 22.8 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | dry | CAM_GATE | 84.0 | 38088.0 | 125.5 | 18.3 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | dry | CAM_STREET | 215.0 | 94220.0 | 125.5 | 19.2 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | rain | CAM_FLOWERS | 56.0 | 66320.0 | 125.5 | 24.6 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | rain | CAM_GATE | 172.0 | 50306.0 | 125.5 | 25.5 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | low | rain | CAM_STREET | 329.0 | 111554.0 | 125.5 | 19.5 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | dry | CAM_FLOWERS | 42.0 | 56966.0 | 181.7 | 11.2 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | dry | CAM_GATE | 104.0 | 46728.0 | 181.7 | 8.5 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | dry | CAM_STREET | 288.0 | 113512.0 | 181.7 | 9.3 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | rain | CAM_FLOWERS | 46.0 | 76022.0 | 682.4 | 10.1 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | rain | CAM_GATE | 187.0 | 66344.0 | 682.4 | 9.5 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| forward_plus | medium | rain | CAM_STREET | 373.0 | 130950.0 | 682.4 | 8.6 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | dry | CAM_FLOWERS | 37.0 | 56966.0 | 147.6 | 13.5 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | dry | CAM_GATE | 91.0 | 49118.0 | 147.6 | 13.8 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | dry | CAM_STREET | 242.0 | 112940.0 | 147.6 | 13.3 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | rain | CAM_FLOWERS | 55 | 80010 | 410.7 | 10.1 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | rain | CAM_GATE | 166 | 66344 | 410.7 | 14.0 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |
| mobile | medium | rain | CAM_STREET | 329 | 130950 | 410.7 | 8.7 (software: ignore) | llvmpipe (LLVM 20.1.2, 256 b |

### Look stats (baseline, medium tier, forward_plus)

| image | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |
|---|---|---|---|---|---|---|---|
| CAM_FLOWERS_dry_medium.png | 44.5 | 18.7 | 23.8 | 89.6 | 0.483 | 18.9 | 34.8 |
| CAM_GATE_dry_medium.png | 56.2 | 15.0 | 28.3 | 93.4 | 0.498 | 20.0 | 29.3 |
| CAM_STREET_dry_medium.png | 53.9 | 17.0 | 30.6 | 93.4 | 0.467 | 18.9 | 26.5 |
| CAM_FLOWERS_rain_medium.png | 52.4 | 15.7 | 33.4 | 88.6 | 0.176 | 0.4 | 18.5 |
| CAM_GATE_rain_medium.png | 66.4 | 11.0 | 39.8 | 90.6 | 0.121 | -4.2 | -0.1 |
| CAM_STREET_rain_medium.png | 64.2 | 11.5 | 44.6 | 89.2 | 0.089 | -1.7 | 2.7 |
