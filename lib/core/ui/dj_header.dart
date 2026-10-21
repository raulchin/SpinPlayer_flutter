import 'package:flutter/material.dart';

class DjHeader extends StatelessWidget {
  const DjHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final radioLandscape = size.width >= 900 && size.height <= 720;

    return SizedBox(
      height: radioLandscape ? 78 : 118,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _EqualizerBackdrop(),

          /*Positioned(
            left: 14,
            top: 18,
            child: IconButton(
              onPressed: () {},
              icon: const Icon(Icons.menu_rounded, size: 28),
            ),
          ),*/

          Center(
            child: Image.asset(
              'assets/images/logo_dj_dev.png',
              width: radioLandscape ? 160 : 230,
              fit: BoxFit.contain,
            ),
          ),

          /*Positioned(
            right: 20,
            top: 23,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded, size: 28),
                Positioned(
                  right: 1,
                  top: 1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF1124),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),*/

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: const Color(0xFFFF1124),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF1124).withValues(alpha: 0.75),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EqualizerBackdrop extends StatelessWidget {
  const _EqualizerBackdrop();

  @override
  Widget build(BuildContext context) {
    const bars = <double>[
      42.0,
      66,
      52,
      30,
      74,
      96,
      60,
      36,
      48,
      112,
      72,
      40,
      20,
      54,
      80,
      44,
      34,
      92,
      62,
      28,
      52,
      110,
      78,
      46,
      24,
      60,
      86,
      42
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(color: Colors.black),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < bars.length; i++)
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: bars[i],
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: i.isEven ? 0.07 : 0.035),
                        const Color(0xFFFF1124).withValues(alpha: 0.18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
