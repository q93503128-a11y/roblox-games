# Asset sources and art status

All production PNGs listed here are original assets generated for this project with OpenAI ImageGen. The approved reference screenshots informed the bright, outlined SD fantasy direction; no third-party game art or logos were used.

| Project file | Use | Roblox Image Asset ID | Upload status |
| --- | --- | ---: | --- |
| `ForestCourier_StateAtlas_2x2.png` | Initial Open Cloud upload check; retained for comparison | `126755187299166` | Active, moderation reviewing; not used by the renderer |
| `ForestCourier_DirectionalAtlas_4x2.png` | Idle, run, attack, hit; left and right facing rows | `115252094729058` | Active, approved, published |
| `ForestCourier_TraversalAtlas_2x2.png` | Jump, fall, ladder up, ladder down | `130308330109600` | Active, approved, published |
| `Leafback_StateAtlas_3x2.png` | Idle, move, attack, hit, defeat | `113466496880798` | Active, approved, published |
| `ForestCourier_WeaponAtlas_2x2.png` | Starter and crystal sword overlays, both directions | `122307006309017` | Active, approved, published |
| `Solbaram_FarBackground.png` | Far parallax sky, mountains and floating castle | `113099392481980` | Active, approved, published |
| `Solbaram_Midground.png` | Mid parallax islands and waterfalls | `79361414297135` | Active, approved, published |
| `Solbaram_Foreground.png` | Transparent near-camera foliage | `135516847764749` | Active, approved, published |
| `Solbaram_PlatformTile.png` | Repeatable grass and stone platform surface | `130539791420652` | Active, approved, published |

Atlases use equal cells and a feet-aligned pivot. The renderer maps world collision coordinates independently from sprite bounds, so art scaling does not change movement or platform collision.
