import '../../features/clan_feed/tharavadu_list.dart';

/// ════════════════════════════════════════════════════════════════════════════
/// TharavaduMasterService
/// Backward-compatible adapter delegating fully to TharavaduService.
/// ════════════════════════════════════════════════════════════════════════════
class TharavaduMasterService {
  static List<String> get cachedList => TharavaduService.tharavaduNames;
  static List<String> get bandhuList => TharavaduService.bandhuNames;
  static List<String> get panthiList => TharavaduService.panthiNames;

  // റിയൽ-ടൈം സ്ട്രീം: Centralized TharavaduService live stream
  static Stream<List<String>> get liveTharavaduListStream =>
      TharavaduService.staticLiveNamesStream;
  static Stream<List<String>> get liveBandhuListStream =>
      TharavaduService.staticLiveBandhuNamesStream;
  static Stream<List<String>> get livePanthiListStream =>
      TharavaduService.staticLivePanthiNamesStream;

  // അഡ്മിൻ പുതിയ തറവാട് ചേർക്കുമ്പോൾ
  static Future<void> addTharavadu(String name,
      {String? subName, String type = 'bandhu'}) async {
    await TharavaduService.instance.addTharavadu(
      name: name,
      subName: subName,
      type: type,
    );
  }

  // അഡ്മിൻ പേര് തിരുത്തുമ്പോൾ (Edit / Update)
  static Future<void> updateTharavadu(String docId, String newName,
      {String? subName}) async {
    await TharavaduService.instance.updateTharavadu(docId, {
      'name': newName.trim(),
      'name_ml': newName.trim(),
      if (subName != null) 'sub_name': subName.trim(),
      if (subName != null) 'subName': subName.trim(),
    });
  }

  // അഡ്മിൻ ഡിലീറ്റ് ചെയ്യുമ്പോൾ
  static Future<void> deleteTharavadu(String docId) async {
    await TharavaduService.instance.deleteTharavadu(docId);
  }
}
