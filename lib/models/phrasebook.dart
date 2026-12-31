/// A phrasebook list. [words] are the English main words of built-in entries,
/// so every list works offline in every language.
class Topic {
  const Topic(this.name, this.words);

  final String name;
  final List<String> words;
}

const phrasebook = [
  Topic('Everyday', [
    'hello', 'good morning', 'good evening', 'good night', 'how are you',
    'what is your name', 'my name is', 'please', 'thank you', 'sorry', 'yes',
    'no', "I don't understand", "I don't know", 'no problem', 'welcome',
    'goodbye', 'see you later', 'help me', 'congratulations', 'happy birthday',
    'happy new year', 'I love you',
  ]),
  Topic('Travel', [
    'where', 'where is it', 'here', 'there', 'near', 'far', 'airport',
    'station', 'train', 'bus', 'car', 'boat', 'road', 'bridge', 'hotel',
    'room', 'toilet', 'key', 'bank', 'money', 'police', 'city', 'village',
    'beach', 'temple', 'today', 'tomorrow', 'time',
  ]),
  Topic('Hospital', [
    'help me', 'hospital', 'doctor', 'nurse', 'medicine', 'pain', 'fever',
    'cough', 'health', 'head', 'stomach', 'back', 'neck', 'shoulder', 'knee',
    'leg', 'hand', 'eye', 'ear', 'tooth', 'heart', 'blood', 'bone', 'skin',
  ]),
  Topic('Food', [
    'food', 'water', 'rice', 'bread', 'egg', 'fish', 'chicken', 'meat',
    'vegetable', 'fruit', 'milk', 'tea', 'coffee', 'juice', 'sugar', 'salt',
    'pepper', 'chilli', 'spicy', 'sweet', 'hot', 'cold', 'breakfast', 'lunch',
    'dinner', 'plate', 'cup', 'spoon', 'hungry', 'thirsty',
  ]),
  Topic('Shopping', [
    'how much is this', 'price', 'money', 'shop', 'market', 'buy', 'sell',
    'pay', 'bag', 'clothes', 'shirt', 'shoe', 'hat', 'umbrella', 'big',
    'small', 'new', 'old', 'good', 'bad', 'one', 'two', 'three', 'four',
    'five', 'ten', 'hundred', 'thousand',
  ]),
];
