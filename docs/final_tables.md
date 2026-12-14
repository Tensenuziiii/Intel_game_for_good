### Draw calls / primitives / video memory

Software Vulkan (llvmpipe): draw calls, primitives and memory are valid; **FPS is not measured here** (see the laptop command at the end).

| renderer | tier | weather | CAM_STREET dc / prim | CAM_GATE dc / prim | CAM_FLOWERS dc / prim | CAM_MARKET dc / prim | video MB |
|---|---|---|---|---|---|---|---|
| forward_plus | low | dry | 396 / 253 k | 260 / 190 k | 58 / 158 k | 168 / 147 k | 128.7 |
| forward_plus | low | rain | 480 / 268 k | 261 / 200 k | 59 / 167 k | 169 / 156 k | 128.7 |
| forward_plus | medium | dry | 496 / 305 k | 312 / 233 k | 67 / 188 k | 207 / 185 k | 176.2 |
| forward_plus | medium | rain | 562 / 324 k | 306 / 249 k | 70 / 207 k | 218 / 207 k | 227.1 |
| forward_plus | high | dry | 536 / 337 k | 335 / 260 k | 83 / 213 k | 239 / 215 k | 179.2 |
| forward_plus | high | rain | 602 / 365 k | 331 / 285 k | 79 / 238 k | 242 / 242 k | 230.1 |
| mobile | low | dry | 387 / 253 k | 259 / 190 k | 57 / 158 k | 168 / 147 k | 92.3 |
| mobile | low | rain | 475 / 268 k | 260 / 200 k | 58 / 167 k | 169 / 156 k | 92.3 |
| mobile | medium | dry | 472 / 303 k | 309 / 232 k | 66 / 188 k | 207 / 185 k | 129.8 |
| mobile | medium | rain | 548 / 324 k | 305 / 249 k | 69 / 207 k | 218 / 207 k | 167.7 |
| mobile | high | dry | 521 / 337 k | 335 / 260 k | 82 / 213 k | 231 / 212 k | 132.6 |
| mobile | high | rain | 588 / 365 k | 329 / 284 k | 77 / 238 k | 242 / 242 k | 170.8 |

### Look stats per tier (Forward+; the grade is the same on every tier)

| camera | weather | tier | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |
|---|---|---|---|---|---|---|---|---|---|
| CAM_STREET | dry | low | 53.6 | 23.7 | 7.3 | 94.6 | 0.346 | -1.4 | 24.3 |
| CAM_STREET | dry | medium | 52.0 | 22.6 | 8.8 | 94.6 | 0.356 | -1.7 | 28.9 |
| CAM_STREET | dry | high | 52.4 | 23.3 | 9.1 | 94.8 | 0.347 | -1.8 | 27.0 |
| CAM_STREET | rain | low | 46.5 | 16.3 | 5.0 | 82.4 | 0.223 | -2.0 | 6.5 |
| CAM_STREET | rain | medium | 45.8 | 16.2 | 5.8 | 82.4 | 0.217 | -1.9 | 6.3 |
| CAM_STREET | rain | high | 46.0 | 16.3 | 5.8 | 82.4 | 0.213 | -1.9 | 4.2 |
| CAM_GATE | dry | low | 63.4 | 18.0 | 19.2 | 91.9 | 0.373 | 0.5 | 16.5 |
| CAM_GATE | dry | medium | 64.2 | 17.4 | 21.2 | 89.2 | 0.362 | 0.8 | 11.4 |
| CAM_GATE | dry | high | 64.3 | 17.7 | 20.8 | 89.2 | 0.365 | -1.4 | 9.6 |
| CAM_GATE | rain | low | 51.5 | 9.3 | 29.2 | 68.8 | 0.117 | -2.8 | 0.6 |
| CAM_GATE | rain | medium | 52.2 | 9.1 | 30.3 | 68.6 | 0.118 | -2.8 | -1.2 |
| CAM_GATE | rain | high | 52.2 | 9.0 | 30.5 | 68.6 | 0.12 | -2.9 | -1.8 |
| CAM_FLOWERS | dry | low | 47.2 | 20.5 | 15.2 | 81.8 | 0.378 | 0.7 | 18.6 |
| CAM_FLOWERS | dry | medium | 47.6 | 20.9 | 13.6 | 83.9 | 0.376 | 0.9 | 19.5 |
| CAM_FLOWERS | dry | high | 47.8 | 21.2 | 13.4 | 84.1 | 0.376 | 0.9 | 18.4 |
| CAM_FLOWERS | rain | low | 30.6 | 12.1 | 21.2 | 62.7 | 0.145 | -1.3 | -0.2 |
| CAM_FLOWERS | rain | medium | 29.1 | 12.6 | 21.5 | 63.9 | 0.139 | -1.0 | 0.3 |
| CAM_FLOWERS | rain | high | 28.8 | 12.9 | 21.6 | 65.7 | 0.14 | -0.9 | -0.0 |
| CAM_MARKET | dry | low | 52.6 | 18.6 | 15.4 | 92.8 | 0.384 | 3.8 | 21.3 |
| CAM_MARKET | dry | medium | 53.1 | 19.7 | 14.1 | 93.1 | 0.393 | 1.9 | 23.1 |
| CAM_MARKET | dry | high | 52.7 | 21.0 | 13.0 | 94.5 | 0.39 | 0.4 | 19.4 |
| CAM_MARKET | rain | low | 41.3 | 12.0 | 23.4 | 68.2 | 0.151 | -1.7 | 2.0 |
| CAM_MARKET | rain | medium | 40.9 | 13.4 | 18.8 | 68.6 | 0.156 | -1.7 | 2.6 |
| CAM_MARKET | rain | high | 41.7 | 13.2 | 18.9 | 70.0 | 0.159 | -1.5 | 0.8 |
