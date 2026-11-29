import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/photo.dart';
import 'models.dart';

/// The sample world the app opens on. Dates are relative to today, so there
/// is always a trip coming up, one under way and one to post.
abstract final class Sample {
  static final DateTime today = DateUtils.dateOnly(DateTime.now());

  static DateTime at(int dayOffset, int hour, [int minute = 0]) =>
      today.add(Duration(days: dayOffset, hours: hour, minutes: minute));

  static DateTime ago({int days = 0, int hours = 0}) =>
      DateTime.now().subtract(Duration(days: days, hours: hours));

  static int _t(int hour, [int minute = 0]) => hour * 60 + minute;

  static const people = <Person>[
    Person(
      id: 'p-mai',
      name: 'Mai Thảo Nguyễn',
      handle: '@maithao',
      base: 'Hà Giang, Vietnam',
      bio:
          'Highland rider. I have ridden the Hà Giang loop in every month of '
          'the year — ask me which ones to avoid.',
      tint: Color(0xFF55705B),
      style: 'Highland rider',
      friends: 318,
      mutuals: 6,
      cover: Photos.quanBaRoad,
    ),
    Person(
      id: 'p-paeng',
      name: 'Rafael Dizon',
      handle: '@paeng',
      base: 'Coron, Philippines',
      bio:
          'Banca builder turned island skipper. Knows which lagoons empty out '
          'after four o\'clock.',
      tint: Color(0xFF4B6A80),
      style: 'Island sailor',
      friends: 204,
      mutuals: 3,
      cover: Photos.coronLagoon,
    ),
    Person(
      id: 'p-ayu',
      name: 'Ayu Larasati',
      handle: '@ayu.summits',
      base: 'Lombok, Indonesia',
      bio:
          'Rinjani guide and porter-rights advocate. Ginger coffee at 2 a.m. '
          'is a love language.',
      tint: Color(0xFF7D5F43),
      style: 'Volcano guide',
      friends: 271,
      mutuals: 2,
      cover: Photos.segaraAnak,
    ),
    Person(
      id: 'p-khamla',
      name: 'Khamla Phommachanh',
      handle: '@khamla',
      base: 'Luang Prabang, Laos',
      bio: 'Boatman\'s son. I map the Mekong\'s sandbars every dry season.',
      tint: Color(0xFF5F7050),
      style: 'River keeper',
      friends: 142,
      mutuals: 1,
      cover: Photos.mekongSunset,
    ),
    Person(
      id: 'p-dara',
      name: 'Dara Chenda',
      handle: '@dara.walks',
      base: 'Siem Reap, Cambodia',
      bio: 'Ethnographer. Dawn walks to the temples nobody else gets up for.',
      tint: Color(0xFF8A5446),
      style: 'Culture seeker',
      friends: 388,
      mutuals: 4,
      cover: Photos.bengMealeaRuins,
    ),
    Person(
      id: 'p-niran',
      name: 'Niran Wongsakul',
      handle: '@niran.maps',
      base: 'Chiang Mai, Thailand',
      bio: 'Cartographer. I ride every route twice before I share it.',
      tint: Color(0xFF465049),
      style: 'Cartographer',
      friends: 512,
      mutuals: 5,
      cover: Photos.maeHongSonRoad,
    ),
    Person(
      id: 'p-hana',
      name: 'Hana Aziz',
      handle: '@hana.eats',
      base: 'Penang, Malaysia',
      bio:
          'Street-food archivist. Midnight hawker stalls and the families '
          'behind them.',
      tint: Color(0xFF8C6443),
      style: 'Food wanderer',
      friends: 640,
      mutuals: 7,
      cover: Photos.georgeTown,
    ),
    Person(
      id: 'p-joel',
      name: 'Joel Dulnuan',
      handle: '@joel.terraces',
      base: 'Banaue, Philippines',
      bio: 'Ifugao farmer and trail steward. Please stay on the dikes.',
      tint: Color(0xFF56653F),
      style: 'Terrace steward',
      friends: 97,
      mutuals: 2,
      cover: Photos.batadVillage,
    ),
    Person(
      id: 'p-lea',
      name: 'Léa Fontaine',
      handle: '@lea.slow',
      base: 'Hội An, Vietnam',
      bio:
          'Slow traveller on a one-year loop. Collecting recipes, not '
          'stamps.',
      tint: Color(0xFF6E5F7C),
      style: 'Slow traveller',
      friends: 76,
      mutuals: 1,
      cover: Photos.hoiAnStreet,
    ),
  ];

  /// Already your friends when you first sign in.
  static const friendIds = {'p-mai', 'p-hana', 'p-niran', 'p-lea'};

  // Stories ──────────────────────────────────────────────────────────────

  static final stories = <Story>[
    Story(
      id: 's-mapileng',
      authorId: 'p-mai',
      title: 'The Fog Does Not Lift at Mã Pí Lèng',
      subtitle:
          'Four days on the Hà Giang loop, where the road is cut into the '
          'limestone and the clouds keep their own schedule.',
      cover: Photos.haGiangFog,
      place: 'Mã Pí Lèng Pass, Vietnam',
      point: const LatLng(23.2315, 105.4078),
      createdAt: ago(hours: 3),
      blocks: const [
        TextBlock(
          'We left Hà Giang City at six, before the trucks, with two litres '
          'of fuel strapped behind the seat because the map promised a '
          'station at Yên Minh and **the map has lied to me before**.',
        ),
        TextBlock(
          'By the second morning the road had narrowed to a single lane of '
          'patched asphalt pinned to the cliff. A grandmother sold us boiled '
          'eggs and *refused change*.',
        ),
        ImageBlock(
          Photos.maPiLengParapet,
          caption: 'The parapet, an hour into the fog.',
        ),
        TextBlock(
          'Mã Pí Lèng did not show itself. The Nho Quế River, eight hundred '
          'metres below, existed only as a sound. We waited an hour on the '
          'stone wall. It never cleared. *I have stopped thinking of that as '
          'a loss.*',
        ),
        ImageBlock(Photos.nhoQueGorge, caption: 'The gorge, two days later.'),
        TextBlock(
          '**Ride it Quản Bạ first, Mã Pí Lèng third**, so the hardest roads '
          'come once your hands have learned the bike. Carry cash for the '
          'whole loop and keep a spare day for weather.',
        ),
      ],
    ),
    Story(
      id: 's-calamianes',
      authorId: 'p-paeng',
      title: 'Six Islands and a Broken Outrigger',
      subtitle:
          'Sailing the Calamianes on a family banca — and the afternoon we '
          'spent lashing bamboo on a beach with no name.',
      cover: Photos.coronBanca,
      place: 'Coron, Philippines',
      point: const LatLng(11.9530, 120.2310),
      createdAt: ago(days: 1, hours: 2),
      blocks: const [
        TextBlock(
          'The banca is called the *Tala* — "star" — and it is twelve metres '
          'of marine plywood, bamboo and conviction.',
        ),
        ImageBlock(Photos.kayanganLake, caption: 'Kayangan, after four.'),
        TextBlock(
          'On the third afternoon the starboard outrigger cracked against a '
          'swell. Nobody panicked. We spent two hours splinting bamboo in '
          'the shade of a tamarind tree. **It was the best afternoon of the '
          'trip.**',
        ),
        ImageBlock(Photos.coronLagoon),
      ],
    ),
    Story(
      id: 's-hoian',
      authorId: 'p-lea',
      collaboratorIds: const ['me'],
      title: 'Lantern Hour in Hội An',
      subtitle:
          'Two of us, one rented bicycle, and a grandmother who would not '
          'share her cao lầu recipe.',
      cover: Photos.hoiAnLanterns,
      place: 'Hội An, Vietnam',
      point: const LatLng(15.8801, 108.3380),
      createdAt: ago(days: 2),
      blocks: const [
        TextBlock(
          'We wrote this one together, on the steps of the Japanese Bridge, '
          'arguing about which lantern colour was best. *Léa says red.*',
        ),
        ImageBlock(Photos.hoiAnStreet),
        TextBlock(
          'Go after six, when the day-trippers leave. **Walk, don\'t ride**, '
          'and eat wherever the stools are smallest.',
        ),
      ],
    ),
    Story(
      id: 's-rinjani',
      authorId: 'p-ayu',
      title: 'Before Dawn on the Rim of Rinjani',
      subtitle:
          'Three days around Lombok\'s great caldera, measured in '
          'switchbacks, porters\' songs and the slow arrival of light.',
      cover: Photos.rinjaniDawn,
      place: 'Mount Rinjani, Indonesia',
      point: const LatLng(-8.3935, 116.4590),
      createdAt: ago(days: 3),
      blocks: const [
        TextBlock(
          '"Small steps, every step." The summit push is three hours of '
          'scree that slides back half a pace for every pace you climb.',
        ),
        ImageBlock(Photos.rinjaniRim),
        TextBlock(
          'At 3,300 metres the wind arrived and we turned around without '
          'discussion. Two hours later we watched the sun come up and light '
          'the smoking cone in the lake below.',
        ),
        ImageBlock(Photos.segaraAnak, caption: 'Segara Anak from the rim.'),
        TextBlock(
          '**Ask your operator, directly, what they pay their porters.**',
        ),
      ],
    ),
    Story(
      id: 's-pakbeng',
      authorId: 'p-khamla',
      title: 'Slow Boat, Morning Fog',
      subtitle: 'Two days down the Mekong, and the silence of the alms round.',
      cover: Photos.pakbengBoats,
      place: 'Pakbeng, Laos',
      point: const LatLng(19.8936, 101.1336),
      createdAt: ago(days: 4),
      blocks: const [
        TextBlock(
          'The boat leaves when it is full, which is to say when the captain '
          'decides it is. Bring a cushion; the benches are *historic*.',
        ),
        ImageBlock(Photos.mekongSunset),
        TextBlock(
          'At Pakbeng the monks walk at first light. **Stay back, stay '
          'quiet**, and let the town have its morning.',
        ),
      ],
    ),
    Story(
      id: 's-bengmealea',
      authorId: 'p-dara',
      title: 'Where the Trees Are Winning',
      subtitle:
          'An hour alone with the gibbons at Beng Mealea, before the buses.',
      cover: Photos.bengMealeaTrees,
      place: 'Beng Mealea, Cambodia',
      point: const LatLng(13.4762, 104.2383),
      createdAt: ago(days: 6),
      blocks: const [
        TextBlock(
          'Beng Mealea was never restored. Roots hold the galleries the way '
          'hands hold a bowl — **gently, and completely**.',
        ),
        ImageBlock(Photos.bengMealeaRuins),
        TextBlock('Arrive at opening time and walk the outer wall first.'),
      ],
    ),
    Story(
      id: 's-trangan',
      authorId: 'me',
      title: 'Rowing Through Tràng An',
      subtitle: 'Nine caves, one grandmother rowing with her feet.',
      cover: Photos.trangAn,
      place: 'Tràng An, Ninh Bình',
      point: const LatLng(20.2506, 105.8977),
      createdAt: ago(days: 11),
      blocks: const [
        TextBlock(
          'Our rower was a grandmother called Hoa, who steered the sampan '
          'with her feet and narrated the whole three hours *without once '
          'looking at the water*.',
        ),
        TextBlock(
          'In the longest cave you lie flat in the boat and the limestone '
          'passes a hand\'s width above your face. Then the light comes back '
          'all at once, green and enormous.',
        ),
        TextBlock(
          '**Go after three**, when the tour groups have gone back to Hà Nội.',
        ),
      ],
    ),
    Story(
      id: 's-lanha',
      authorId: 'me',
      title: 'A Night on Lan Hạ Bay',
      subtitle: 'The same sea of limestone as Hạ Long, a tenth of the boats.',
      cover: Photos.lanHa,
      place: 'Cát Bà, Vietnam',
      point: const LatLng(20.7480, 107.0480),
      createdAt: ago(days: 40),
      blocks: const [
        TextBlock(
          'Skip Hạ Long and take the ferry to Cát Bà. **Lan Hạ is the same '
          'sea of limestone** with a tenth of the boats.',
        ),
        ImageBlock(Photos.haLongBay, caption: 'From the kayak.'),
        TextBlock(
          'At dusk the water lit up with plankton every time a paddle went '
          'in. *Nobody said a word.*',
        ),
      ],
    ),
    Story(
      id: 's-kuangsi',
      authorId: 'me',
      title: 'Nine Pools Above Luang Prabang',
      subtitle: 'Milk to turquoise, an hour on a tree root.',
      cover: Photos.kuangSi,
      place: 'Kuang Si, Laos',
      point: const LatLng(19.7490, 101.9930),
      createdAt: ago(days: 20),
      published: false,
      blocks: const [
        TextBlock(
          'I meant to swim in the top pool and ended up sitting on a root '
          'for an hour, watching the water turn from milk to turquoise.',
        ),
      ],
    ),
  ];

  // Plans ────────────────────────────────────────────────────────────────

  static final plans = <TripPlan>[
    // Yours: under way today.
    TripPlan(
      id: 'tp-hanoi',
      authorId: 'me',
      title: 'Hà Nội in Two Days',
      summary: 'Temples, lakes and as much bún chả as one person can eat.',
      cover: Photos.vanMieu,
      start: today.subtract(const Duration(days: 1)),
      companionIds: const ['p-hana'],
      days: [
        PlanDay(
          id: 'd-hn1',
          stops: [
            Stop(
              id: 'st-hn1',
              name: 'Temple of Literature',
              minutes: _t(8),
              point: const LatLng(21.0293, 105.8355),
            ),
            Stop(
              id: 'st-hn2',
              name: 'Hoàn Kiếm Lake',
              minutes: _t(17),
              point: const LatLng(21.0287, 105.8524),
            ),
            Stop(
              id: 'st-hn3',
              name: 'Bún chả on Hàng Mành',
              minutes: _t(19),
              point: const LatLng(21.0336, 105.8499),
            ),
          ],
        ),
        PlanDay(
          id: 'd-hn2',
          stops: [
            Stop(
              id: 'st-hn4',
              name: 'Long Biên Bridge at dawn',
              minutes: _t(6),
              point: const LatLng(21.0430, 105.8590),
            ),
            Stop(
              id: 'st-hn5',
              name: 'Egg coffee, Hàng Gai',
              minutes: _t(9),
              point: const LatLng(21.0336, 105.8520),
            ),
          ],
        ),
      ],
    ),
    // Yours: coming up.
    TripPlan(
      id: 'tp-hagiang',
      authorId: 'me',
      title: 'Hà Giang Loop',
      summary: 'Four days over the Đồng Văn plateau, with Mai leading.',
      cover: Photos.haGiangPeak,
      start: today.add(const Duration(days: 2)),
      companionIds: const ['p-mai'],
      days: [
        PlanDay(
          id: 'd-hg1',
          stops: [
            Stop(
              id: 'st-hg1',
              name: 'Hà Giang City',
              minutes: _t(7),
              point: const LatLng(22.8233, 104.9836),
            ),
            Stop(
              id: 'st-hg2',
              name: 'Heaven\'s Gate, Quản Bạ',
              minutes: _t(10, 30),
              point: const LatLng(23.0702, 104.9900),
            ),
            Stop(
              id: 'st-hg3',
              name: 'Yên Minh homestay',
              minutes: _t(17),
              point: const LatLng(23.1210, 105.1400),
            ),
          ],
        ),
        PlanDay(
          id: 'd-hg2',
          stops: [
            Stop(
              id: 'st-hg4',
              name: 'Sủng Là valley',
              minutes: _t(8),
              point: const LatLng(23.2050, 105.2440),
            ),
            Stop(
              id: 'st-hg5',
              name: 'Đồng Văn old quarter',
              minutes: _t(12),
              point: const LatLng(23.2785, 105.3610),
            ),
          ],
        ),
        PlanDay(
          id: 'd-hg3',
          stops: [
            Stop(
              id: 'st-hg6',
              name: 'Mã Pí Lèng Pass',
              minutes: _t(8),
              point: const LatLng(23.2315, 105.4078),
            ),
            Stop(
              id: 'st-hg7',
              name: 'Nho Quế river boat',
              minutes: _t(11),
              point: const LatLng(23.2450, 105.4150),
            ),
            Stop(
              id: 'st-hg8',
              name: 'Mèo Vạc',
              minutes: _t(16),
              point: const LatLng(23.1580, 105.4060),
            ),
          ],
        ),
        PlanDay(
          id: 'd-hg4',
          stops: [
            Stop(
              id: 'st-hg9',
              name: 'Du Già',
              minutes: _t(9),
              point: const LatLng(22.9020, 105.1680),
            ),
            Stop(
              id: 'st-hg10',
              name: 'Back to Hà Giang City',
              minutes: _t(16),
              point: const LatLng(22.8233, 104.9836),
            ),
          ],
        ),
      ],
    ),
    // Yours: travelled, one day written up, ready to post.
    TripPlan(
      id: 'tp-ninhbinh',
      authorId: 'me',
      title: 'Ninh Bình Weekend',
      summary: 'Caves by boat, a climb above the rice fields.',
      cover: Photos.trangAn,
      start: today.subtract(const Duration(days: 12)),
      days: [
        PlanDay(
          id: 'd-nb1',
          note:
              'Hoa rowed us through nine caves with her feet. Hang Múa at '
              'sunset — 500 steps, worth every one.',
          photos: const [Photos.trangAn],
          stops: [
            Stop(
              id: 'st-nb1',
              name: 'Tràng An boat landing',
              minutes: _t(8),
              point: const LatLng(20.2506, 105.8977),
            ),
            Stop(
              id: 'st-nb2',
              name: 'Hang Múa viewpoint',
              minutes: _t(15, 30),
              point: const LatLng(20.2320, 105.9330),
            ),
          ],
        ),
        PlanDay(
          id: 'd-nb2',
          stops: [
            Stop(
              id: 'st-nb3',
              name: 'Tam Cốc by bicycle',
              minutes: _t(7, 30),
              point: const LatLng(20.2160, 105.9370),
            ),
            Stop(
              id: 'st-nb4',
              name: 'Bái Đính pagoda',
              minutes: _t(13),
              point: const LatLng(20.2730, 105.8650),
            ),
          ],
        ),
      ],
    ),
    // Yours: earlier trips, posted.
    TripPlan(
      id: 'tp-luang',
      authorId: 'me',
      title: 'Luang Prabang, Slowly',
      summary: 'Three days of temples, the night market and Kuang Si.',
      cover: Photos.luangPrabang,
      start: today.subtract(const Duration(days: 44)),
      posted: true,
      postedAt: ago(days: 40),
      days: [
        PlanDay(
          id: 'd-lp1',
          note: 'Alms round at dawn, then sticky rice by the river.',
          photos: const [Photos.luangPrabang],
          stops: [
            Stop(
              id: 'st-lp1',
              name: 'Wat Xieng Thong',
              minutes: _t(6),
              point: const LatLng(19.8970, 102.1420),
            ),
          ],
        ),
        PlanDay(
          id: 'd-lp2',
          note: 'Kuang Si before the tour vans.',
          photos: const [Photos.kuangSi],
          stops: [
            Stop(
              id: 'st-lp2',
              name: 'Kuang Si Falls',
              minutes: _t(8),
              point: const LatLng(19.7490, 101.9930),
            ),
          ],
        ),
        PlanDay(
          id: 'd-lp3',
          stops: [
            Stop(
              id: 'st-lp3',
              name: 'Mount Phousi at sunset',
              minutes: _t(17),
              point: const LatLng(19.8920, 102.1347),
            ),
          ],
        ),
      ],
    ),
    TripPlan(
      id: 'tp-lanha',
      authorId: 'me',
      title: 'Lan Hạ Kayak Weekend',
      summary: 'Two days on the quiet side of Hạ Long.',
      cover: Photos.lanHa,
      start: today.subtract(const Duration(days: 64)),
      posted: true,
      postedAt: ago(days: 60),
      days: [
        PlanDay(
          id: 'd-lh1',
          note: 'Ferry to Cát Bà, kayaks out to the floating village.',
          photos: const [Photos.lanHa],
          stops: [
            Stop(
              id: 'st-lh1',
              name: 'Cát Bà harbour',
              minutes: _t(9),
              point: const LatLng(20.7230, 107.0480),
            ),
          ],
        ),
        PlanDay(
          id: 'd-lh2',
          note: 'Plankton lit up the water at night.',
          photos: const [Photos.haLongBay],
          stops: [
            Stop(
              id: 'st-lh2',
              name: 'Lan Hạ Bay',
              minutes: _t(10),
              point: const LatLng(20.7480, 107.0480),
            ),
          ],
        ),
      ],
    ),
    // Friends': posted.
    TripPlan(
      id: 'tp-maehongson',
      authorId: 'p-niran',
      title: 'Mae Hong Son Loop in Four Days',
      summary:
          '762 curves to Pai and beyond. I rode it twice so you don\'t '
          'get lost once.',
      cover: Photos.maeHongSonRoad,
      start: today.subtract(const Duration(days: 9)),
      posted: true,
      postedAt: ago(hours: 7),
      days: [
        PlanDay(
          id: 'd-mh1',
          note: 'Leave Chiang Mai before eight to beat the minivans.',
          photos: const [Photos.maeHongSonRoad],
          stops: [
            Stop(
              id: 'st-mh1',
              name: 'Chiang Mai old city',
              minutes: _t(7, 30),
              point: const LatLng(18.7883, 98.9853),
            ),
            Stop(
              id: 'st-mh2',
              name: 'Fuel at Mae Malai',
              minutes: _t(9),
              point: const LatLng(19.1340, 98.8790),
            ),
            Stop(
              id: 'st-mh3',
              name: 'Pai',
              minutes: _t(14),
              point: const LatLng(19.3591, 98.4422),
            ),
          ],
        ),
        PlanDay(
          id: 'd-mh2',
          note: 'Pai Canyon at sunset — go early for a spot on the ridge.',
          photos: const [Photos.paiCanyon],
          stops: [
            Stop(
              id: 'st-mh4',
              name: 'Pai Canyon',
              minutes: _t(17),
              point: const LatLng(19.3096, 98.4541),
            ),
          ],
        ),
        PlanDay(
          id: 'd-mh3',
          stops: [
            Stop(
              id: 'st-mh5',
              name: 'Mae Hong Son town',
              minutes: _t(15),
              point: const LatLng(19.3020, 97.9654),
            ),
          ],
        ),
        PlanDay(
          id: 'd-mh4',
          stops: [
            Stop(
              id: 'st-mh6',
              name: 'Mae Sariang',
              minutes: _t(13),
              point: const LatLng(18.1660, 97.9330),
            ),
            Stop(
              id: 'st-mh7',
              name: 'Back to Chiang Mai',
              minutes: _t(19),
              point: const LatLng(18.7883, 98.9853),
            ),
          ],
        ),
      ],
    ),
    TripPlan(
      id: 'tp-coron',
      authorId: 'p-paeng',
      title: 'Coron Island Hopping, Three Days',
      summary: 'Lagoons in the order the day boats don\'t visit them.',
      cover: Photos.kayanganLake,
      start: today.subtract(const Duration(days: 15)),
      posted: true,
      postedAt: ago(days: 5),
      days: [
        PlanDay(
          id: 'd-co1',
          note: 'Kayangan after four: the lake to yourself.',
          photos: const [Photos.kayanganLake, Photos.coronLagoon],
          stops: [
            Stop(
              id: 'st-co1',
              name: 'Coron town pier',
              minutes: _t(7),
              point: const LatLng(11.9986, 120.2043),
            ),
            Stop(
              id: 'st-co2',
              name: 'Kayangan Lake',
              minutes: _t(16),
              point: const LatLng(11.9530, 120.2310),
            ),
          ],
        ),
        PlanDay(
          id: 'd-co2',
          photos: const [Photos.bancaShallows],
          stops: [
            Stop(
              id: 'st-co3',
              name: 'Malcapuya Island',
              minutes: _t(9),
              point: const LatLng(11.7590, 120.1150),
            ),
          ],
        ),
        PlanDay(
          id: 'd-co3',
          stops: [
            Stop(
              id: 'st-co4',
              name: 'Twin Lagoon',
              minutes: _t(10),
              point: const LatLng(11.9420, 120.2140),
            ),
          ],
        ),
      ],
    ),
  ];

  // Schedule ─────────────────────────────────────────────────────────────

  static final schedule = <ScheduleItem>[
    ScheduleItem(
      id: 'sc-bike',
      title: 'Pick up the rental bike',
      place: 'Old Quarter, Hà Nội',
      start: at(0, 15),
      note: 'Bring passport and 2,000,000 VND deposit.',
    ),
    ScheduleItem(
      id: 'sc-pack',
      title: 'Pack for Hà Giang',
      place: 'Guesthouse',
      start: at(0, 20),
      length: const Duration(hours: 2),
    ),
    ScheduleItem(
      id: 'sc-bus',
      title: 'Sleeper bus to Hà Giang',
      place: 'Mỹ Đình bus station',
      start: at(1, 20),
      length: const Duration(hours: 7),
      peopleIds: const ['p-mai'],
      note: 'Bottom bunks, booked. The air-con is arctic.',
    ),
    ScheduleItem(
      id: 'sc-dinner',
      title: 'Dinner with Mai\'s family',
      place: 'Đồng Văn',
      start: at(3, 19),
      length: const Duration(hours: 2),
      peopleIds: const ['p-mai'],
    ),
    ScheduleItem(
      id: 'sc-visa',
      title: 'Visa extension appointment',
      place: 'Immigration office, Hà Nội',
      start: at(9, 9),
    ),
    // The archive.
    ScheduleItem(
      id: 'sc-duonglam',
      title: 'Day trip to Đường Lâm',
      place: 'Đường Lâm, Sơn Tây',
      start: at(-3, 8, 30),
      length: const Duration(hours: 7),
    ),
    ScheduleItem(
      id: 'sc-cooking',
      title: 'Cooking class',
      place: 'Hoàn Kiếm, Hà Nội',
      start: at(-6, 18),
      length: const Duration(hours: 3),
      peopleIds: const ['p-hana'],
    ),
    ScheduleItem(
      id: 'sc-westlake',
      title: 'Sunrise run around West Lake',
      place: 'Hồ Tây, Hà Nội',
      start: at(-17, 5, 30),
    ),
    ScheduleItem(
      id: 'sc-museum',
      title: 'Women\'s Museum',
      place: 'Hoàn Kiếm, Hà Nội',
      start: at(-25, 10),
      length: const Duration(hours: 2),
      peopleIds: const ['p-lea'],
    ),
  ];

  // Interactions ─────────────────────────────────────────────────────────

  /// What others have already given each post.
  static const reactions = <String, Map<Reaction, int>>{
    's-mapileng': {
      Reaction.love: 128,
      Reaction.inspired: 41,
      Reaction.wantToGo: 13,
    },
    's-calamianes': {Reaction.love: 190, Reaction.wantToGo: 51},
    's-hoian': {Reaction.love: 44, Reaction.inspired: 10},
    's-rinjani': {Reaction.love: 240, Reaction.wow: 70},
    's-pakbeng': {Reaction.love: 70, Reaction.inspired: 18},
    's-bengmealea': {Reaction.love: 95, Reaction.wow: 25},
    's-trangan': {Reaction.love: 52, Reaction.wantToGo: 12},
    's-lanha': {Reaction.love: 33, Reaction.inspired: 8},
    'tp-maehongson': {Reaction.inspired: 88, Reaction.wantToGo: 45},
    'tp-coron': {Reaction.love: 61, Reaction.wantToGo: 37},
  };

  static final comments = <String, List<Comment>>{
    's-mapileng': [
      Comment(
        id: 'c1',
        authorId: 'p-niran',
        text: 'Third time lucky — it cleared for me in March.',
        at: ago(hours: 2),
      ),
      Comment(
        id: 'c1r1',
        authorId: 'p-mai',
        text: "Good to know. I'll go back for it in March.",
        at: ago(hours: 2).add(const Duration(minutes: 20)),
        parentId: 'c1',
      ),
      Comment(
        id: 'c2',
        authorId: 'p-lea',
        text: 'Saving this for my loop next month.',
        at: ago(hours: 1),
      ),
    ],
    'tp-maehongson': [
      Comment(
        id: 'c3',
        authorId: 'p-mai',
        text: 'Copied! Doing it in January.',
        at: ago(hours: 5),
      ),
    ],
    's-trangan': [
      Comment(
        id: 'c4',
        authorId: 'p-hana',
        text: 'Hoa is a legend. Did she sing?',
        at: ago(days: 10),
      ),
      Comment(
        id: 'c4r1',
        authorId: 'me',
        text: 'All the way back to the pier.',
        at: ago(days: 9),
        parentId: 'c4',
      ),
    ],
  };

  /// Everyone else's reactions to comments.
  static const commentReactions = <String, Map<Reaction, int>>{
    'c1': {Reaction.love: 4, Reaction.inspired: 1},
    'c1r1': {Reaction.love: 2},
    'c2': {Reaction.wantToGo: 3},
    'c3': {Reaction.love: 6},
    'c4': {Reaction.love: 2, Reaction.wow: 1},
  };
}
