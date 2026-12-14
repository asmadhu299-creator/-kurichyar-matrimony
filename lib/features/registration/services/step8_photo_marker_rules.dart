/// Classification of blocked Step 8 (`P-108`) profile photos based solely on
/// metadata markers and filename/path/MIME signals.
enum Step8MetadataBlockKind { aiGenerated, screenshot, syntheticFormat }

/// Matched metadata indicator returned by [Step8PhotoMarkerRules].
class Step8MetadataMatch {
  final Step8MetadataBlockKind kind;
  final String reasonCode;
  final String signal;

  const Step8MetadataMatch({
    required this.kind,
    required this.reasonCode,
    required this.signal,
  });
}

/// Centralized rules matching AI-generated and screenshot indicators across
/// filename/path/MIME values and EXIF/XMP/PNG/JPEG/WebP/HEIC metadata fields.
class Step8PhotoMarkerRules {
  Step8PhotoMarkerRules._();

  static const Set<String> blockedNonPhotoMimeTypes = {
    'image/svg+xml',
    'image/gif',
    'image/x-icon',
    'image/vnd.microsoft.icon',
  };

  static const List<String> _explicitAiMarkers = [
    'midjourney',
    'nijijourney',
    'dall-e',
    'dall·e',
    'dall_e',
    'dalle',
    'openai',
    'chatgpt',
    'gpt-image',
    'sora',
    'stable_diffusion',
    'stable-diffusion',
    'stablediffusion',
    'stable diffusion',
    'sdxl',
    'comfyui',
    'automatic1111',
    'a1111',
    'fooocus',
    'invokeai',
    'civitai',
    'leonardo.ai',
    'leonardo_ai',
    'leonardo-ai',
    'leonardo ai',
    'adobe firefly',
    'adobe_firefly',
    'adobe-firefly',
    'generative fill',
    'generative expand',
    'made with google ai',
    'generated with gemini',
    'gemini_generated',
    'gemini-generated',
    'gemini generated',
    'google imagen',
    'synthid',
    'meta_ai',
    'meta-ai',
    'imagine with meta',
    'imagine_meta',
    'grok_image',
    'grok-image',
    'bing image creator',
    'bing_image_creator',
    'copilot designer',
    'copilot_designer',
    'ideogram',
    'nightcafe',
    'craiyon',
    'dreamstudio',
    'dream_by_wombo',
    'starryai',
    'artbreeder',
    'playgroundai',
    'playground ai',
    'krea_ai',
    'krea-ai',
    'krea.ai',
    'novelai',
    'seaart',
    'tensor_art',
    'tensor.art',
    'lexica',
    'clipdrop',
    'getimg.ai',
    'runwayml',
    'pika.art',
    'faceapp',
    'remini',
    'lensa',
    'toonme',
    'avatarify',
    'deepfake',
    'faceswap',
    'face_swap',
    'face-swap',
    'insightface',
    'black forest labs',
    'flux.1',
    'stability ai',
    'stability.ai',
    'trainedalgorithmicmedia',
    'compositewithtrainedalgorithmicmedia',
    'c2pa.ai_generated',
    'ai_generative_training',
    'photoroom ai',
    'meitu ai',
    'generative ai',
    'generativeai',
  ];

  static final List<RegExp> _boundedPathAiRegexes = [
    RegExp(
      r'(?:^|[^a-z0-9])ai[-_.\s]+(generated|gen|photo|image|img|pic|portrait|avatar|face|headshot|art|render|enhanced|upscaled|filter|creation)(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(generated|created|made)[-_.\s]+(by|with)[-_.\s]+ai(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])synthetic[-_.\s]+(face|portrait|photo|image|avatar)(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(aigenerated|aiphoto|aiavatar|aiportrait|mj[-_]?v[4567]|firefly|meta\s+ai)(?:$|[^a-z0-9])',
    ),
  ];

  static final List<RegExp> _boundedMetadataAiRegexes = [
    RegExp(
      r'(?:^|[^a-z0-9])(ai[-_\s]?generated|generated[-_\s]+by[-_\s]+ai|created[-_\s]+with[-_\s]+ai|made[-_\s]+with[-_\s]+ai)(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(synthetic[-_\s]?media|algorithmicmedia)(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(software|creator|generator|source)\s*[:=]\s*ai(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(grok|kling|roop|voila|wombo|imagen[-_.\s]?[234]|flux[-_.\s]?(?:1|pro|dev|schnell)|gpt[-_.\s]?image[-_.\s]?1)(?:$|[^a-z0-9])',
    ),
    RegExp(r'negative\s+prompt\s*:'),
    RegExp(r'cfg\s+scale\s*:'),
  ];

  static const List<String> _explicitScreenshotMarkers = [
    'screencaptureui',
    'com.apple.screencapture',
    'kmditemisscreencapture',
    'isscreencapture',
    'apple screenshot',
    'android screenshot',
    'com.android.systemui',
    'com.miui.screenshot',
    'com.samsung.android.app.smartcapture',
    'com.coloros.screenshot',
    'com.oplus.screenshot',
    'com.oneplus.screenshot',
    'com.huawei.screenrecorder',
    'com.vivo.upslide',
    'smartcapture',
    'snipping tool',
    'snipping_tool',
    'snippingtool',
    'snip & sketch',
    'snipaste',
    'greenshot',
    'lightshot',
    'sharex',
    'snagit',
    'flameshot',
    'scrcpy',
    'gnome-screenshot',
    'xfce4-screenshooter',
    'org.kde.spectacle',
    'kde spectacle',
    'ksnip',
    'cleanshot',
    'gyazo',
    'skitch',
    'monosnap',
  ];

  static final List<RegExp> _boundedScreenshotRegexes = [
    RegExp(
      r'(?:^|[^a-z0-9])(screenshots?|screen[-_.\s]?shots?|screen[-_.\s]?captures?|screencap|screen[-_.\s]?cap|scrn[-_.\s]?shot)(?:$|[^a-z0-9])',
    ),
    RegExp(
      r'(?:^|[^a-z0-9])(usercomment|software|description|creatortool)\s*[:=>]\s*screen[-_\s]?capture(?:$|[^a-z0-9])',
    ),
  ];

  static final RegExp _screenshotPathShortPrefix = RegExp(
    r'(?:^|[/\\\s])ss[-_]\d{4,}(?:[-_]\d+)*(?:$|[^a-z0-9])',
  );

  /// Inspects filename, file path, and MIME type without checking pixel data.
  static Step8MetadataMatch? matchPathAndMime({
    String? fileName,
    String? filePath,
    String? mimeType,
  }) {
    final cleanMime = (mimeType ?? '').trim().toLowerCase();
    if (cleanMime.isNotEmpty && blockedNonPhotoMimeTypes.contains(cleanMime)) {
      return Step8MetadataMatch(
        kind: Step8MetadataBlockKind.syntheticFormat,
        reasonCode: 'synthetic_mime',
        signal: cleanMime,
      );
    }

    final combined = [
      if (fileName != null && fileName.trim().isNotEmpty) fileName.trim(),
      if (filePath != null && filePath.trim().isNotEmpty) filePath.trim(),
    ].join(' ').toLowerCase();

    if (combined.isEmpty) return null;

    final aiSignal = _matchAiSignals(combined, includePathPatterns: true);
    if (aiSignal != null) {
      return Step8MetadataMatch(
        kind: Step8MetadataBlockKind.aiGenerated,
        reasonCode: 'ai_filename_or_path',
        signal: aiSignal,
      );
    }

    final screenshotSignal = _matchScreenshotSignals(
      combined,
      includePathPatterns: true,
    );
    if (screenshotSignal != null) {
      return Step8MetadataMatch(
        kind: Step8MetadataBlockKind.screenshot,
        reasonCode: 'screenshot_filename_or_path',
        signal: screenshotSignal,
      );
    }
    return null;
  }

  /// Inspects combined container metadata text (EXIF, XMP, PNG chunks, JPEG COM).
  static Step8MetadataMatch? matchMetadataText(
    String rawText, {
    required String aiReasonCode,
    required String screenshotReasonCode,
  }) {
    final normalized = rawText.toLowerCase();
    if (normalized.trim().isEmpty) return null;

    final aiSignal = _matchAiSignals(normalized, includePathPatterns: false);
    if (aiSignal != null) {
      return Step8MetadataMatch(
        kind: Step8MetadataBlockKind.aiGenerated,
        reasonCode: aiReasonCode,
        signal: aiSignal,
      );
    }

    final screenshotSignal = _matchScreenshotSignals(
      normalized,
      includePathPatterns: false,
    );
    if (screenshotSignal != null) {
      return Step8MetadataMatch(
        kind: Step8MetadataBlockKind.screenshot,
        reasonCode: screenshotReasonCode,
        signal: screenshotSignal,
      );
    }
    return null;
  }

  static String? _matchAiSignals(
    String normalized, {
    required bool includePathPatterns,
  }) {
    for (final marker in _explicitAiMarkers) {
      if (normalized.contains(marker)) return marker;
    }
    final regexes =
        includePathPatterns ? _boundedPathAiRegexes : _boundedMetadataAiRegexes;
    for (final re in regexes) {
      final m = re.firstMatch(normalized);
      if (m != null) return m.group(0)?.trim();
    }
    if (!includePathPatterns) {
      if (normalized.contains('"class_type"') &&
          (normalized.contains('"ksampler"') ||
              normalized.contains('"checkpointloadersimple"') ||
              normalized.contains('"cliptextencode"'))) {
        return 'comfyui_workflow';
      }
      if (normalized.contains('steps:') &&
          normalized.contains('sampler:') &&
          normalized.contains('seed:')) {
        return 'diffusion_generation_params';
      }
    }
    return null;
  }

  static String? _matchScreenshotSignals(
    String normalized, {
    required bool includePathPatterns,
  }) {
    for (final marker in _explicitScreenshotMarkers) {
      if (normalized.contains(marker)) return marker;
    }
    for (final re in _boundedScreenshotRegexes) {
      final m = re.firstMatch(normalized);
      if (m != null) return m.group(0)?.trim();
    }
    if (includePathPatterns) {
      final m = _screenshotPathShortPrefix.firstMatch(normalized);
      if (m != null) return m.group(0)?.trim();
    }
    return null;
  }
}
