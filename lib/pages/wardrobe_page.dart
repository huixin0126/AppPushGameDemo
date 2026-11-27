import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../widgets/common.dart';

/// 衣柜：推送 / 邮件 / 商城发放的装扮都在这里，点一下穿上，再点一下脱下。
///   路由 /wardrobe    Deeplink gamedemo://app/wardrobe、petgame://wardrobe
class WardrobePage extends StatefulWidget {
  const WardrobePage({super.key});

  @override
  State<WardrobePage> createState() => _WardrobePageState();
}

class _WardrobePageState extends State<WardrobePage> {
  final g = GameState.instance;

  /// 进页面时记下哪些是“新”的，页面上显示“新”角标；离开前都算看过了。
  late final Set<String> _newOnOpen = {...g.newCostumes};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => g.markCostumesSeen());
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '衣柜',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) {
          // 目录里的装扮 + 推送发来的目录外装扮（比如控制台随手填的 emoji）。
          final extra = g.ownedCostumes
              .where((e) => Catalog.costume(e) == null)
              .map((e) => Costume(emoji: e, name: '限定装扮', source: '推送发放'));
          final all = [...Catalog.costumes, ...extra];
          final owned = all.where((c) => g.ownedCostumes.contains(c.emoji)).length;
          final current = Catalog.costume(g.costume);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Panel(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  PetAvatar(size: 130), // 不能 const，否则换装后不重绘
                  const SizedBox(height: 8),
                  Text(
                    g.costume == null
                        ? '${g.petName}现在没有穿装扮'
                        : '${g.petName}穿着 ${current?.name ?? '限定装扮'} ${g.costume}',
                    style: const TextStyle(
                        color: GameColors.ink, fontWeight: FontWeight.w800),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text('已拥有 $owned / ${all.length}  ·  点一下穿上，再点一下脱下',
                    style: const TextStyle(color: GameColors.inkSoft, fontSize: 12)),
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.78,
                children: [for (final c in all) _tile(c)],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(Costume c) {
    final have = g.ownedCostumes.contains(c.emoji);
    final wearing = g.costume == c.emoji;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (!have) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('${c.name}：${c.source}')));
          return;
        }
        g.setCostume(wearing ? null : c.emoji);
      },
      child: Panel(
        color: wearing ? const Color(0xFFFFE3EE) : null,
        padding: const EdgeInsets.all(8),
        child: Stack(clipBehavior: Clip.none, children: [
          SizedBox.expand(
            child: Opacity(
              opacity: have ? 1 : 0.35,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(c.emoji, style: const TextStyle(fontSize: 38)),
                  const SizedBox(height: 4),
                  Text(c.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: GameColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    wearing ? '穿戴中' : (have ? '已拥有' : '未获得'),
                    style: TextStyle(
                        color: wearing ? GameColors.primary : GameColors.inkSoft,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          if (c.limited)
            Positioned(left: 0, top: 0, child: _badge('限定', GameColors.gold)),
          if (_newOnOpen.contains(c.emoji))
            Positioned(right: 0, top: 0, child: _badge('新', const Color(0xFFE5675C))),
        ]),
      ),
    );
  }

  Widget _badge(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration:
            BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
        child: Text(t,
            style: const TextStyle(
                color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
      );
}
