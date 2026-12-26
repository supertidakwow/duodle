import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Curated Indonesian couple prompt packs shared by Tebak Coretan and
/// Telepati Coretan. Pure local data — zero network or DB dependency.
enum PromptPack {
  habits,
  moments,
  absurd,
  romantic;

  String get label => switch (this) {
    habits => 'Kebiasaan',
    moments => 'Momen Kita',
    absurd => 'Absurd',
    romantic => 'Romantis',
  };

  Color get tint => switch (this) {
    habits => DuodleTheme.butterCard,
    moments => DuodleTheme.oliveCard,
    absurd => DuodleTheme.blush,
    romantic => DuodleTheme.creamCard,
  };
}

const Map<PromptPack, List<String>> couplePromptPacks = {
  PromptPack.habits: [
    'Ekspresi pas lapar',
    'Gaya tidur paling aneh',
    'Kalau lagi ngambek',
    'Wajah bangun tidur',
    'Pose wajib pas difoto',
    'Gaya makan paling ribet',
    'Reaksi pas lihat promo',
    'Pas lagi nyari barang yang hilang',
    'Ekspresi pas ketahuan bohong',
    'Kebiasaan aneh sebelum tidur',
    'Cara pegang HP sambil tiduran',
    'Ekspresi pas dengar gosip seru',
    'Gaya ngopi pagi',
    'Pas lagi fokus banget kerja',
    'Ekspresi pas salah kirim chat',
    'Reaksi pas kehujanan',
    'Pas lagi nunggu balasan chat',
    'Gaya nyanyi di kamar mandi',
  ],
  PromptPack.moments: [
    'Makanan wajib pas jalan',
    'Kencan impian kita',
    'Momen paling kocak berdua',
    'Minuman favorit pasangan',
    'Tempat pertama kita ketemu',
    'Barang yang selalu ada di tas',
    'Film atau tontonan bareng favorit',
    'Camilan tengah malam kita',
    'Kendaraan andalan pas pergi',
    'Cuaca paling enak buat jalan',
    'Hadiah paling berkesan',
    'Spot foto favorit kita',
    'Momen paling bikin panik lucu',
    'Rencana liburan impian',
    'Lagu yang selalu ngingetin kita',
    'Outfit andalan pas kencan',
    'Hal paling sering kita debat lucu',
    'Aktivitas hari Minggu ideal',
  ],
  PromptPack.absurd: [
    'Kalau pasangan jadi hewan',
    'Rumah kita 10 tahun lagi',
    'Superhero versi kamu',
    'Kalau kita tinggal di bulan',
    'Desain mobil impian absurd',
    'Monster imut penjaga kulkas',
    'Kalau pasangan jadi karakter kartun',
    'Peliharaan impian yang aneh',
    'Menu restoran buatan kita',
    'Kostum Halloween kembar kocak',
    'Robot asisten rumah tangga kita',
    'Pulau rahasia punya kita',
    'Pasangan versi kakek-nenek',
    'Kalau kita punya kekuatan super',
    'Bentuk kue ulang tahun paling aneh',
    'Kalau kucing kita jadi presiden',
    'Mesin waktu buat balik ke kemarin',
    'Alat ajaib buat bangun pagi',
  ],
  PromptPack.romantic: [
    'Hal kecil yang bikin luluh',
    'Tempat ternyaman berdua',
    'Kenangan favorit kita',
    'Pelukan paling ditunggu',
    'Simbol kecil cinta kita',
    'Mimpi masa depan bersama',
    'Pemandangan sore favorit',
    'Sudut rumah idaman kita',
    'Hal yang paling bikin kangen',
    'Janji sederhana buat kita',
    'Bunga atau tanaman buat pasangan',
    'Momen paling tenang berdua',
    'Catatan kecil di meja makan',
    'Perjalanan jauh yang ingin diulang',
    'Sarapan spesial di tempat tidur',
    'Tanda khas kalian berdua',
    'Waktu paling indah bareng kamu',
    'Rumah kecil impian kita',
  ],
};

/// Flattens selected packs (falling back to all packs if empty) and shuffles
/// without repeats for a session deck.
List<({PromptPack pack, String text})> shuffledPrompts(
  Set<PromptPack> packs, [
  Random? rng,
]) {
  final active = packs.isEmpty ? PromptPack.values : packs;
  final deck = <({PromptPack pack, String text})>[
    for (final pack in active)
      for (final text in couplePromptPacks[pack] ?? const <String>[])
        (pack: pack, text: text),
  ];
  deck.shuffle(rng ?? Random());
  return deck;
}
