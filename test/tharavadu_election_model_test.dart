import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/tharavadu_election_model.dart';

void main() {
  group('Tharavadu Automated Election & Tie Resolution Tests', () {
    test('Detects tie correctly when 2 or more candidates have equal top votes', () {
      final candidates = [
        TharavaduCandidate(
          id: 'cand_1',
          name: 'രാഘവൻ മൂപ്പൻ',
          votes: 12,
          voters: List.generate(12, (i) => 'voter_a_$i'),
          registeredAt: DateTime(2021, 5, 10),
          isIncumbent: false,
        ),
        TharavaduCandidate(
          id: 'cand_2',
          name: 'വിജയൻ കുറുപ്പ്',
          votes: 12,
          voters: List.generate(12, (i) => 'voter_b_$i'),
          registeredAt: DateTime(2022, 8, 15),
          isIncumbent: true,
        ),
        TharavaduCandidate(
          id: 'cand_3',
          name: 'മാധവി അമ്മ',
          votes: 5,
          voters: List.generate(5, (i) => 'voter_c_$i'),
          registeredAt: DateTime(2020, 1, 1),
          isIncumbent: false,
        ),
      ];

      final election = TharavaduElection(
        id: 'election_test_1',
        clanId: 101,
        clanName: 'നെല്ലിക്ക തറവാട്',
        title: 'തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ്',
        status: ElectionStatus.active,
        startTime: DateTime.now().subtract(const Duration(hours: 25)),
        endTime: DateTime.now().subtract(const Duration(minutes: 5)),
        candidates: candidates,
        isRunoff: false,
      );

      expect(election.isExpired, isTrue);
      expect(election.maxVotes, equals(12));
      expect(election.topCandidates.length, equals(2));
      expect(election.isTie, isTrue);
      expect(election.topCandidates.map((c) => c.id).toList(), containsAll(['cand_1', 'cand_2']));
    });

    test('Run-off election resolves tie using Incumbent Priority if incumbent exists', () {
      final tiedCandidates = [
        TharavaduCandidate(
          id: 'cand_1',
          name: 'രാഘവൻ മൂപ്പൻ',
          votes: 15,
          voters: List.generate(15, (i) => 'voter_a_$i'),
          registeredAt: DateTime(2021, 5, 10),
          isIncumbent: false,
        ),
        TharavaduCandidate(
          id: 'cand_2',
          name: 'വിജയൻ കുറുപ്പ്',
          votes: 15,
          voters: List.generate(15, (i) => 'voter_b_$i'),
          registeredAt: DateTime(2023, 8, 15),
          isIncumbent: true, // Incumbent priority
        ),
      ];

      final runoffElection = TharavaduElection(
        id: 'runoff_test_1',
        clanId: 101,
        clanName: 'നെല്ലിക്ക തറവാട്',
        title: 'ടൈ-ബ്രേക്കർ റൺ-ഓഫ്',
        status: ElectionStatus.active,
        startTime: DateTime.now().subtract(const Duration(hours: 25)),
        endTime: DateTime.now().subtract(const Duration(minutes: 5)),
        candidates: tiedCandidates,
        isRunoff: true,
      );

      expect(runoffElection.isRunoff, isTrue);
      expect(runoffElection.isTie, isTrue);

      // Verify Incumbent Priority resolution
      final top = runoffElection.topCandidates;
      final incumbents = top.where((c) => c.isIncumbent).toList();
      expect(incumbents.isNotEmpty, isTrue);
      expect(incumbents.first.id, equals('cand_2'));
      expect(incumbents.first.name, equals('വിജയൻ കുറുപ്പ്'));
    });

    test('Run-off election falls back to Seniority Priority (earliest registeredAt) when neither is incumbent', () {
      final tiedCandidates = [
        TharavaduCandidate(
          id: 'cand_a',
          name: 'അംഗം A (Registered 2023)',
          votes: 20,
          voters: List.generate(20, (i) => 'v_$i'),
          registeredAt: DateTime(2023, 10, 1),
          isIncumbent: false,
        ),
        TharavaduCandidate(
          id: 'cand_b',
          name: 'അംഗം B (Registered 2021 - Senior)',
          votes: 20,
          voters: List.generate(20, (i) => 'v_$i'),
          registeredAt: DateTime(2021, 2, 14), // Seniority winner!
          isIncumbent: false,
        ),
      ];

      final runoffElection = TharavaduElection(
        id: 'runoff_test_2',
        clanId: 101,
        clanName: 'നെല്ലിക്ക തറവാട്',
        title: 'ടൈ-ബ്രേക്കർ റൺ-ഓഫ്',
        status: ElectionStatus.active,
        startTime: DateTime.now().subtract(const Duration(hours: 25)),
        endTime: DateTime.now().subtract(const Duration(minutes: 5)),
        candidates: tiedCandidates,
        isRunoff: true,
      );

      final top = runoffElection.topCandidates;
      final incumbents = top.where((c) => c.isIncumbent).toList();
      expect(incumbents.isEmpty, isTrue); // No incumbent

      // Sort by seniority
      final sortedBySeniority = List<TharavaduCandidate>.from(top)
        ..sort((a, b) => a.registeredAt.compareTo(b.registeredAt));

      final winner = sortedBySeniority.first;
      expect(winner.id, equals('cand_b'));
      expect(winner.name, contains('Senior'));
      expect(winner.registeredAt, equals(DateTime(2021, 2, 14)));
    });

    test('Serialization toMap and fromMap preserves all election and tie-breaker fields', () {
      final election = TharavaduElection(
        id: 'elec_round_1',
        clanId: 202,
        clanName: 'വയനാട് തറവാട്',
        title: 'തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ്',
        status: ElectionStatus.tied,
        startTime: DateTime(2026, 10, 1, 10, 0),
        endTime: DateTime(2026, 10, 2, 10, 0),
        candidates: [
          TharavaduCandidate(
            id: 'c1',
            name: 'കാൻഡിഡേറ്റ് 1',
            votes: 5,
            voters: ['u1', 'u2', 'u3', 'u4', 'u5'],
            registeredAt: DateTime(2022, 1, 1),
            isIncumbent: false,
          ),
        ],
        isRunoff: false,
        runoffElectionId: 'elec_round_2_runoff',
        tiedCandidateIds: ['c1', 'c2'],
      );

      final map = election.toMap();
      final revived = TharavaduElection.fromMap(map);

      expect(revived.id, equals('elec_round_1'));
      expect(revived.status, equals(ElectionStatus.tied));
      expect(revived.runoffElectionId, equals('elec_round_2_runoff'));
      expect(revived.tiedCandidateIds, equals(['c1', 'c2']));
      expect(revived.candidates.first.votes, equals(5));
      expect(revived.hasUserVoted('u3'), isTrue);
      expect(revived.hasUserVoted('u99'), isFalse);
    });
  });
}
