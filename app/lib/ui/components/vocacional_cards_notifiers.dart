
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/vocacional_repository.dart';
import '../../domain/vocacionalCard.dart';

part 'vocacional_cards_notifiers.g.dart';

@riverpod
class VocacionalCardsNotifier extends _$VocacionalCardsNotifier {

  List<VocacionalCard> _cards = [];
  int _currentCardIndex = 0;
  bool _started = false;

  @override
  Future<List<VocacionalCard>> build() async {
    _cards = await fetchVocacionalCards();
    return _cards;
  }

  Future<List<VocacionalCard>> fetchVocacionalCards() async {
    final repository = ref.read(vocacionalRepositoryProvider);
    return await repository.fetchVocacionalCards();
  }

  void setStarted() {
    _started = true;
    state = AsyncData(_cards);
  }

  bool get started => _started;

  void setCurrentCardIndex(int index) {
    _currentCardIndex = index;
  }

  VocacionalCard get currentCard => _cards[_currentCardIndex];

  void selectCard(VocacionalCard card) {
    _cards = _cards.map((c) {
      if (c == card) {
        return c.copyWith(selected: true);
      }
      return c;
    }).toList();
    state = AsyncData(_cards);
  }

  void updateSwipeDirection(VocacionalCard card, String direction) {
    _cards = _cards.map((c) {
      if (c == card) {
        return c.copyWith(swipeDirection: direction);
      }
      return c;
    }).toList();
    state = AsyncData(_cards);
  }

  void resetSwipeDirection(VocacionalCard card) {
    _cards = _cards.map((c) {
      if (c == card) {
        return c.copyWith(swipeDirection: '');
      }
      return c;
    }).toList();
    state = AsyncData(_cards);
  }

  List<VocacionalCard> getCards() {
    return state.value!;
  }

}