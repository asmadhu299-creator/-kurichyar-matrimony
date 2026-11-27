const fs = require('fs');
let content = fs.readFileSync('lib/core/widgets/sponsored_banner_card.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

// Replace allPromos with empty list
const promosStart = content.indexOf('  static const List<LocalBusinessPromo> allPromos = [');
const promosEnd = content.indexOf('  ];\n}', promosStart) !== -1
  ? content.indexOf('  ];\n}', promosStart) + 4
  : content.indexOf('  ];\r\n}', promosStart) + 5;

if (promosStart === -1 || promosEnd === -1) {
  console.error('allPromos not found');
  process.exit(1);
}

content = content.substring(0, promosStart) + '  static const List<LocalBusinessPromo> allPromos = [];' + content.substring(promosEnd);

// Replace _activePromo getter and build
const activePromoTarget = `  LocalBusinessPromo get _activePromo {
    if (customPromo != null) return customPromo!;
    final list = LocalBusinessPromo.allPromos;
    final idx = (itemIndex ~/ 5) % list.length;
    return list[idx];
  }`.replace(/\r?\n/g, nl);

const activePromoReplacement = `  LocalBusinessPromo? get _activePromo {
    if (customPromo != null) return customPromo;
    final list = LocalBusinessPromo.allPromos;
    if (list.isEmpty) return null;
    final idx = (itemIndex ~/ 5) % list.length;
    return list[idx];
  }`.replace(/\r?\n/g, nl);

content = content.replace(activePromoTarget, activePromoReplacement);

const buildTarget = `  @override
  Widget build(BuildContext context) {
    // Prepared slot for Google AdMob Banner widget when enabled
    if (adMobBannerWidget != null) {
      return Container(
        margin: margin,
        child: adMobBannerWidget,
      );
    }

    final promo = _activePromo;`.replace(/\r?\n/g, nl);

const buildReplacement = `  @override
  Widget build(BuildContext context) {
    // Prepared slot for Google AdMob Banner widget when enabled
    if (adMobBannerWidget != null) {
      return Container(
        margin: margin,
        child: adMobBannerWidget,
      );
    }

    final promo = _activePromo;
    if (promo == null) {
      return const SizedBox.shrink();
    }`.replace(/\r?\n/g, nl);

content = content.replace(buildTarget, buildReplacement);

fs.writeFileSync('lib/core/widgets/sponsored_banner_card.dart', content, 'utf8');
console.log('Successfully updated sponsored_banner_card.dart');

