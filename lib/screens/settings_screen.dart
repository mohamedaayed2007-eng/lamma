import 'package:flutter/material.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          appBar: AppBar(
            title: const Text('الإعدادات', style: TextStyle(fontSize: 22)),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              _title('المظهر'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _modeChip(context, 'زي النظام', ThemeMode.system, Icons.brightness_auto_rounded),
                  _modeChip(context, 'فاتح', ThemeMode.light, Icons.light_mode_rounded),
                  _modeChip(context, 'داكن', ThemeMode.dark, Icons.dark_mode_rounded),
                ],
              ),
              const SizedBox(height: 26),
              _title('ألوان التطبيق'),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: kThemes.map((t) {
                  final active = settings.themeId == t.id;
                  return GestureDetector(
                    onTap: () => settings.setTheme(t.id),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [t.c1, t.c2],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(
                              color: active ? cs.onSurface : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: active
                              ? const Icon(Icons.check_rounded,
                                  color: Colors.white, size: 28)
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(t.name,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    active ? FontWeight.w800 : FontWeight.w500)),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 26),
              _title('خلفيات المحادثات'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: kWallpapers.map((w) {
                  final active = settings.wallpaperId == w.id;
                  final colors = w.colors ??
                      [
                        cs.surfaceContainerHighest.withAlpha(120),
                        cs.surfaceContainerHighest.withAlpha(200),
                      ];
                  return GestureDetector(
                    onTap: () => settings.setWallpaper(w.id),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          colors: colors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: active ? settings.palette.c1 : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: Stack(
                        children: [
                          if (active)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  gradient: settings.gradient,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 16),
                              ),
                            ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                color: (dark ? Colors.black : Colors.white)
                                    .withAlpha(110),
                                borderRadius: const BorderRadius.vertical(
                                    bottom: Radius.circular(15)),
                              ),
                              child: Text(w.name,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: dark ? Colors.white : Colors.black87,
                                  )),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text('التغيير بيتطبق فورًا وبيفضل محفوظ لما تقفل التطبيق.',
                  style: TextStyle(
                      fontSize: 12, color: cs.onSurface.withAlpha(140))),
            ],
          ),
        );
      },
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _modeChip(
      BuildContext context, String label, ThemeMode m, IconData icon) {
    final active = settings.mode == m;
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => settings.setMode(m),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: active ? settings.gradient : null,
          color: active ? null : cs.surfaceContainerHighest.withAlpha(110),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 18, color: active ? Colors.white : cs.onSurface),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: active ? Colors.white : cs.onSurface,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
