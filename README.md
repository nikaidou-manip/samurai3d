# Simple 3D RPG Prototype (Godot 4.3+)

Prototype action RPG third-person dengan karakter **samurai**, combat sederhana, dan musuh slime.
Dites dengan Godot 4.3 (import FBX/GLB bawaan, tanpa addon).

## Cara membuka
1. Buka **Godot 4.3 atau lebih baru** -> Import -> pilih `project.godot`.
2. Tunggu import selesai (pertama kali agak lama), lalu tekan **F5**.

## Kontrol
| Aksi | Tombol |
|---|---|
| Gerak (jogging) | W A S D |
| Sprint | Shift (tahan) |
| Lompat | Space |
| Dash (juga di udara) | Ctrl atau Q |
| Serang (combo 3 hit) | Klik kiri (tekan lagi saat animasi hampir selesai untuk lanjut combo) |
| Block | Klik kanan atau F (tahan) |
| Skill AoE | E |
| Kamera | Mouse |
| Lepas / tangkap mouse | Esc |

## Mekanik
- **Gerak relatif kamera**, karakter berputar halus ke arah gerak. Jalan memakai clip `run` diperlambat, sprint memakai kecepatan penuh.
- **Lompat** dengan fisika `CharacterBody3D` (ada balok untuk dipanjat).
- **Dash darat**: pose `dash_ground` ditahan, melesat ~4 m (0.35 dtk). **Dash udara**: saat melompat, tekan dash lagi
  (pose `dash_air`, 14 m/s, 0.4 dtk, melayang lurus), 1x per lompatan, reset saat mendarat. Kebal damage di 70% awal, cooldown 1.2 dtk.
- **Combo 3 serangan** (`attack1` -> `attack2` -> `attack3`): hit terjadi di momen ayunan, ada auto-aim ke musuh terdekat,
  input ter-buffer, bisa di-cancel ke dash atau lompat di akhir.
- **Block** (pose guard) menahan 85% damage dari depan.
- **Skill AoE (E)**: memakai clip `attack3` (tebasan melompat) diperlambat; aura emas menguat saat charge, lalu ledakan saat tebasan
  menghantam. Radius 6 m, damage 35, knockback kuat, cooldown 8 dtk, damage yang diterima saat casting dikurangi 50%.
  Efek: ring energi, cakram cahaya, partikel, kilat lampu (`scenes/shockwave.tscn`), layar bergetar.
- **Musuh slime** (`slime.glb`, 3 ekor): bounce idle bawaan, mengejar, menekuk dan memerah sebelum melompat menyerang,
  bisa di-stagger, respawn setelah 4 detik. Ukuran di-skala otomatis (`slime_width`).
- HUD: HP, cooldown dash, cooldown skill, hit counter. Player respawn jika HP habis.

## Catatan teknis tentang aset samurai
- Model (`assets/samurai/idle.fbx`) memakai rig Mixamo 65 tulang. Ukuran aslinya ~4.3 unit, jadi di-skala otomatis ke 1.8 m
  (`target_height`) berdasarkan tinggi tulang.
- `dash_ground.fbx`, `dash_air.fbx`, dan `block.fbx` hanya berisi 1-2 frame (pose, bukan animasi bergerak). Posenya ditahan,
  gerak dash dibuat lewat kode.
- Tidak ada clip power-up untuk samurai, jadi skill AoE memakai `attack3`. Untuk mengganti: tambahkan FBX-nya ke `ANIM_FILES`
  di `scripts/player.gd` dan ubah konstanta `SKILL_CLIP` serta `SKILL_HIT_FRAC` (momen ledakan, 0-1 dari durasi clip).
- Model samurai tidak punya mesh pedang, jadi serangan terlihat tanpa senjata.
- Hips pada clip lompat dibuang gerak vertikalnya (fisika yang melompat), root motion maju clip serangan diterapkan lewat kode.

## Tekstur
Tekstur samurai tidak tertanam di FBX. Letakkan di `assets/samurai/textures/` dengan nama `<material>_baseColor.png`
(juga `_normal.png`, `_emissive.png`); lihat `assets/samurai/textures/README.txt`. Dipasang otomatis oleh `player.gd`.
Selama belum ada, karakter memakai warna placeholder (kulit, celana indigo, topi jerami, dll.).

## Tuning cepat (Inspector node Player, atau konstanta `COMBO` di `scripts/player.gd`)
- Kaki "meluncur" saat lari -> sesuaikan `walk_speed`/`walk_anim_speed` dan `sprint_speed`/`sprint_anim_speed`.
- Timing damage serangan -> ubah `hit` (0-1 dari durasi clip) di `COMBO`; `cancel` = kapan boleh lanjut combo.
- Jarak dash -> `dash_speed`/`dash_time` (darat), `air_dash_speed`/`air_dash_time` (udara).
- Skill: grup **AoE Skill** (radius, damage, cooldown, kecepatan animasi).

## Struktur (semua bisa diedit di editor)
```
main.tscn             dunia: WorldEnvironment, Sun, Arena (Floor + Platform1-3), Player, Enemies (Dummy1-3), HUD
scenes/player.tscn    CharacterBody3D, Pivot/Model (samurai idle.fbx), CameraRig -> SpringArm3D -> Camera3D, ChargeAura, ChargeLight
scenes/dummy.tscn     musuh slime (Body/Slime = slime.glb, Label3D HP)
scenes/shockwave.tscn efek ledakan AoE (Wall, Disc, Particles, Flash)
scripts/              main.gd (input), player.gd, dummy.gd (slime), shockwave.gd, hud.gd
assets/samurai/       FBX samurai (model + animasi) dan folder textures/
assets/enemies/       slime.glb
```
Tombol input didaftarkan lewat kode di `main.gd`. UI HUD dibuat lewat kode di `hud.gd`.

## Hutan: collision otomatis, langit, shader
- `scripts/forest_setup.gd` (terpasang di node `forest` pada `main.tscn`) membuat collision **otomatis saat game jalan**:
  silinder di batang pohon (maks. 6 m, supaya kanopi tidak jadi dinding tak terlihat) dan convex hull untuk batu
  (batu besar / mesh gabungan memakai trimesh). Jenis mesh dikenali dari nama material/texture (`branches`, `leaves`, `rock`, `grass`, ...).
  Tanah dilewati karena sudah punya collision. Cek log `[ForestSetup]` di Output; nyalakan *Debug > Visible Collision Shapes* untuk melihat bentuknya.
  Semua parameter bisa diubah dari Inspector node `forest` (radius, tinggi, trimesh, layer, angin).
- `shaders/sky_sunset.gdshader`: langit sunset prosedural (gradient, matahari mengikuti rotasi node `Sun`, awan bergerak).
- `shaders/foliage_wind.gdshader`: daun bergoyang tertiup angin (dipasang otomatis; matikan lewat `wind_enabled`).
- `Environment` di `main.tscn`: tonemap ACES, glow, SSAO, fog senja, sedikit color grading. `Sun` diturunkan ke golden hour.

## Guard Point, indicator, dan efek perfect dodge
- **Guard Point (GP)** (`scripts/guard_points.gd`, dipakai `player.gd`): tiap block ditekan = -1 GP, tiap 1 detik block ditahan = -1 GP.
  GP habis saat ditahan = guard break (lepas tombol dulu baru bisa block lagi). **Perfect parry** mengembalikan GP yang dipakai block itu.
  GP juga regen pelan saat tidak block. Semua angka bisa diubah di Inspector Player (grup *Guard Point*). Tampil sebagai pip di HUD.
- **Light indicator** (`scripts/light_indicator.gd`): garis telegraph dibuat lebih panjang (11 m) dan lebih tipis (3,5 cm), tebal konstan dengan ujung runcing.
- **Perfect dodge**: slow-mo diperlama (0,55 s -> 0,9 s) dan layar jadi kebiruan lewat `shaders/dodge_tint.gdshader` + `scripts/dodge_tint.gd`
  (matikan dengan `dodge_tint_enabled` di Player).

## Challenge: boss fight
- Menu utama punya tombol **Challenge** (di bawah Play) -> `scenes/challenge.tscn`: arena kotak polos (1 BoxMesh + collision + dinding tak terlihat) berisi Player dan boss **Punisher**.
- **Model boss tidak ikut di repo.** Ekstrak `punisher_-_tales_of_arise.zip` ke `assets/boss/punisher/` (harus ada `scene.gltf`, `scene.bin`, `textures/`, `license.txt`), lalu commit (file `.gltf/.bin/.png` otomatis lewat Git LFS). Tanpa model, boss tampil sebagai kapsul placeholder dan tetap bisa dilawan.
- `scripts/boss.gd`: AI boss. Idle dan jalan (kecepatan gerak disinkronkan dengan langkah kaki), 6 jurus (Fist Slam, Leap Slam, Sweep, Claw Combo; Barrage dan Rampage di fase 2), tiap pukulan didahului garis telegraph merah (`light_indicator`) sehingga bisa di-parry/dodge. Serangan area bisa dihindari dengan melompat.
- **Poise:** perfect parry dan banyak hit menghabiskan poise -> boss berlutut (STAGGER) dan menerima damage +50%. **Fase 2** di HP 50% (mengaum + shockwave, lebih cepat, jurus baru). Player mati -> boss reset penuh. Boss kalah -> VICTORY lalu kembali ke menu.
- `scripts/boss_hud.gd`: bar HP boss (dengan chip damage dan penanda fase 2), bar poise, banner. Semua angka (HP, damage, poise, kecepatan) ada di Inspector node `Boss`; tabel jurus ada di konstanta `ATTACKS` di `boss.gd`.
- Kredit model: lihat `CREDITS.md` (CC-BY-NC, atribusi wajib, bukan untuk komersial).

## Dua jenis serangan musuh, knockback, SFX (boss dan story)
- **Indikator KUNING** = serangan bisa di-**parry** maupun di-**dodge**. **Indikator MERAH** = **hanya bisa di-dodge**: block dan parry ditembus (block pecah, kena penuh). Berlaku untuk boss dan slime di story (tiap serangan ke-3 slime = merah, damage x1.6; atur di `dummy.gd`: `heavy_every`). Musuh baru cukup memanggil `take_damage(damage, posisi, knock, parryable)` dan memasang `light_indicator` dengan `parryable` yang sama.
- **Knockback**: player terdorong menjauh dari penyerang (`knockback_*` di Inspector Player), tidak lagi tertimpa state gerak.
- **Poise boss**: bar lebih tebal, max 150 (perfect parry = 50, jadi 3x parry), lama BREAK 4,5 detik.
- **VFX serangan boss** (`scripts/boss_fx.gd`, `shaders/boss_slash.gdshader`): tebasan tipis dari kepalan + garis angin, atau cincin angin untuk serangan area; warna ikut jenis serangan.
- **SFX**: `assets/audio/sfx/perfect_dodge.mp3` dan `perfect_parry.mp3` (volume di grup *SFX* Player).
- Waktu pukulan boss (`ATTACKS` di `boss.gd`) diukur ulang dari momen dampak asli tiap animasi (resolusi 1/60 detik), dan kilat putih indikator jatuh tepat di frame damage.

## Rantai parry (ala ZZZ) dan reaksi boss saat di-parry
- **Boss kena parry**: terdorong sedikit (~0,8 m) dan stun SANGAT singkat (0,28 dtk). Selama stun, animasi, timeline serangan, dan telegraph ikut membeku, lalu boss melangkah maju kembali (0,22 dtk) sehingga hit berikutnya tetap dalam jangkauan. Combo tidak dibatalkan; hit berikutnya cuma tertunda sebesar stun. Atur di grup *Reaksi parry* node `Boss`.
- **Combo bisa di-parry beruntun**: Claw Combo, Barrage, dan Rampage semua hit-nya KUNING. Serangan tunggal berat (Leap Slam, Sweep) tetap MERAH (hanya dodge).
- **Rantai parry di player**: setelah perfect parry, stance block tetap aktif, jendela parry dibuka lagi dan jadi lebih longgar (0,16 -> 0,30 dtk) selama `chain_parry_grace` (1,6 dtk), tidak ada cooldown, dan GP yang dipakai dikembalikan. Tap block lagi saat rantai aktif untuk membuka jendela baru tanpa melepas stance. HUD menampilkan "PARRY xN". Rantai putus bila terkena hit biasa atau serangan merah.
- Poise boss: parry beruntun tetap memecahkan poise (3x parry), sehingga rantai parry penuh di combo berujung BREAK.
- **Perbaikan bug**: kecepatan animasi boss sebelumnya dihitung ganda (`custom_speed` x `speed_scale`), membuat animasi serangan menyimpang sampai 0,27 dtk dari indikator/damage dan langkah kaki meluncur. Sekarang hanya lewat `speed_scale` (drift < 0,02 dtk).
