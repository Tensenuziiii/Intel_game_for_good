### Level 2 (krm_l2): tiers (Forward+, software Vulkan: draw calls, primitives and memory are valid, FPS is not)

| tier | weather | CAM_STREET dc / prim | CAM_LANE dc / prim | CAM_GATE dc / prim | CAM_FLOWERS dc / prim | video MB |
|---|---|---|---|---|---|---|
| low | dry | 222 / 120 k | 181 / 83 k | 248 / 161 k | 57 / 134 k | 144.6 |
| low | rain | 266 / 135 k | 187 / 85 k | 249 / 170 k | 57 / 134 k | 147.2 |
| medium | dry | 246 / 152 k | 197 / 116 k | 299 / 205 k | 66 / 165 k | 189.7 |
| medium | rain | 277 / 172 k | 178 / 109 k | 292 / 203 k | 66 / 165 k | 243.3 |
| high | dry | 246 / 174 k | 197 / 136 k | 323 / 234 k | 82 / 191 k | 192.7 |
| high | rain | 277 / 202 k | 178 / 130 k | 315 / 231 k | 75 / 188 k | 246.2 |

Look, CAM_STREET (the same grade on every tier):

| weather | tier | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |
|---|---|---|---|---|---|---|---|---|
| dry | low | 46.6 | 23.2 | 7.7 | 94.3 | 0.315 | -6.2 | 24.7 |
| dry | medium | 40.9 | 24.1 | 7.7 | 94.6 | 0.315 | -5.1 | 18.1 |
| dry | high | 40.5 | 24.4 | 7.7 | 94.6 | 0.319 | -5.8 | 17.2 |
| rain | low | 49.5 | 22.7 | 8.2 | 89.3 | 0.286 | -9.4 | 3.9 |
| rain | medium | 42.6 | 22.5 | 8.7 | 90.3 | 0.245 | -9.0 | 0.3 |
| rain | high | 45.0 | 22.6 | 8.7 | 90.5 | 0.252 | -8.9 | -0.5 |

### Level 3 (krm_l3): tiers (Forward+, software Vulkan: draw calls, primitives and memory are valid, FPS is not)

| tier | weather | CAM_STREET dc / prim | CAM_HEAP dc / prim | CAM_FLOWERS dc / prim | CAM_TOP dc / prim | video MB |
|---|---|---|---|---|---|---|
| low | dry | 365 / 213 k | 170 / 156 k | 56 / 136 k | 405 / 220 k | 128.1 |
| low | rain | 420 / 226 k | 219 / 168 k | 57 / 145 k | 447 / 229 k | 128.1 |
| medium | dry | 464 / 264 k | 193 / 186 k | 66 / 165 k | 496 / 268 k | 173.0 |
| medium | rain | 500 / 281 k | 247 / 209 k | 69 / 184 k | 540 / 287 k | 223.9 |
| high | dry | 504 / 297 k | 193 / 208 k | 82 / 191 k | 536 / 301 k | 176.0 |
| high | rain | 540 / 323 k | 247 / 239 k | 78 / 216 k | 580 / 329 k | 226.9 |

Look, CAM_STREET (the same grade on every tier):

| weather | tier | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |
|---|---|---|---|---|---|---|---|---|
| dry | low | 59.0 | 23.6 | 6.2 | 93.2 | 0.432 | -2.2 | 27.1 |
| dry | medium | 57.3 | 23.2 | 7.8 | 93.4 | 0.43 | -2.0 | 34.4 |
| dry | high | 57.5 | 23.8 | 7.8 | 94.6 | 0.417 | -2.0 | 32.4 |
| rain | low | 50.6 | 19.8 | 11.7 | 85.9 | 0.342 | -5.0 | 12.3 |
| rain | medium | 54.2 | 19.8 | 12.2 | 87.8 | 0.342 | -5.2 | 11.6 |
| rain | high | 54.3 | 20.5 | 12.6 | 90.4 | 0.335 | -5.4 | 8.6 |

