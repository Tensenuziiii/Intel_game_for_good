### Draw calls / primitives / video memory

Software Vulkan (llvmpipe): draw calls, primitives and memory are valid; **FPS is not measured here**.

| renderer | tier | weather | CAM_STREET dc / prim | CAM_GATE dc / prim | CAM_FLOWERS dc / prim | CAM_MARKET dc / prim | video MB |
|---|---|---|---|---|---|---|---|
| forward_plus | low | dry | 396 / 253 k | 260 / 190 k | 58 / 158 k | 168 / 147 k | 128.7 |
| forward_plus | low | rain | 483 / 268 k | 261 / 200 k | 59 / 167 k | 169 / 156 k | 128.7 |
| forward_plus | medium | dry | 496 / 305 k | 312 / 233 k | 67 / 188 k | 207 / 185 k | 176.2 |
| forward_plus | medium | rain | 562 / 324 k | 307 / 249 k | 70 / 207 k | 218 / 207 k | 227.1 |
| forward_plus | high | dry | 536 / 337 k | 336 / 260 k | 83 / 213 k | 239 / 215 k | 179.2 |
| forward_plus | high | rain | 602 / 365 k | 330 / 284 k | 79 / 238 k | 242 / 242 k | 230.1 |
| mobile | low | dry | 389 / 253 k | 259 / 190 k | 57 / 158 k | 168 / 147 k | 92.3 |
| mobile | low | rain | 475 / 268 k | 260 / 200 k | 58 / 167 k | 169 / 156 k | 92.3 |
| mobile | medium | dry | 481 / 305 k | 308 / 232 k | 66 / 188 k | 207 / 185 k | 129.8 |
| mobile | medium | rain | 548 / 324 k | 305 / 249 k | 69 / 207 k | 218 / 207 k | 167.7 |
| mobile | high | dry | 521 / 337 k | 331 / 259 k | 82 / 213 k | 231 / 212 k | 132.6 |
| mobile | high | rain | 588 / 365 k | 329 / 284 k | 77 / 238 k | 242 / 242 k | 170.8 |

### Look stats per tier (Forward+; the grade is the same on every tier)

| camera | weather | tier | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |
|---|---|---|---|---|---|---|---|---|---|
| CAM_STREET | dry | low | 53.7 | 23.8 | 7.2 | 94.9 | 0.346 | -1.4 | 24.3 |
| CAM_STREET | dry | medium | 52.0 | 22.6 | 8.8 | 94.6 | 0.356 | -1.6 | 28.9 |
| CAM_STREET | dry | high | 52.5 | 23.3 | 9.2 | 94.8 | 0.348 | -1.8 | 26.9 |
| CAM_STREET | rain | low | 54.1 | 21.0 | 6.7 | 90.5 | 0.331 | -5.2 | 28.4 |
| CAM_STREET | rain | medium | 53.1 | 21.0 | 8.2 | 90.3 | 0.316 | -3.9 | 27.8 |
| CAM_STREET | rain | high | 54.2 | 21.4 | 8.1 | 90.6 | 0.309 | -4.3 | 23.8 |
| CAM_GATE | dry | low | 63.4 | 18.0 | 19.2 | 91.9 | 0.373 | 0.5 | 16.6 |
| CAM_GATE | dry | medium | 64.2 | 17.4 | 21.2 | 89.2 | 0.362 | 0.8 | 11.4 |
| CAM_GATE | dry | high | 64.3 | 17.7 | 20.8 | 89.2 | 0.365 | -1.4 | 9.6 |
| CAM_GATE | rain | low | 56.1 | 15.9 | 21.8 | 85.0 | 0.247 | -2.4 | 3.3 |
| CAM_GATE | rain | medium | 57.0 | 15.6 | 23.5 | 83.4 | 0.239 | -1.5 | -1.2 |
| CAM_GATE | rain | high | 57.1 | 15.7 | 23.7 | 83.5 | 0.241 | -2.4 | -2.4 |
| CAM_FLOWERS | dry | low | 47.2 | 20.5 | 15.2 | 81.8 | 0.378 | 0.7 | 18.6 |
| CAM_FLOWERS | dry | medium | 47.6 | 20.9 | 13.6 | 83.9 | 0.375 | 0.9 | 19.5 |
| CAM_FLOWERS | dry | high | 47.8 | 21.2 | 13.4 | 84.1 | 0.376 | 0.9 | 18.3 |
| CAM_FLOWERS | rain | low | 34.9 | 13.7 | 20.5 | 75.3 | 0.249 | 2.4 | 0.8 |
| CAM_FLOWERS | rain | medium | 34.0 | 14.7 | 18.5 | 77.3 | 0.23 | 2.9 | 1.2 |
| CAM_FLOWERS | rain | high | 34.0 | 15.2 | 18.3 | 77.2 | 0.232 | 2.8 | -0.0 |
| CAM_MARKET | dry | low | 52.6 | 18.6 | 15.4 | 92.8 | 0.384 | 3.8 | 21.4 |
| CAM_MARKET | dry | medium | 53.1 | 19.7 | 14.1 | 93.1 | 0.393 | 1.9 | 23.1 |
| CAM_MARKET | dry | high | 52.4 | 21.1 | 12.1 | 94.5 | 0.389 | 0.0 | 19.3 |
| CAM_MARKET | rain | low | 42.3 | 17.2 | 20.2 | 85.8 | 0.264 | -2.4 | 5.0 |
| CAM_MARKET | rain | medium | 42.6 | 19.5 | 18.3 | 86.8 | 0.251 | -1.6 | 6.0 |
| CAM_MARKET | rain | high | 43.6 | 19.4 | 18.3 | 87.5 | 0.255 | -1.3 | 0.8 |
