// 번역기에 맡기면 뜻이 틀리는 급여 표현.
// 예: '협의'를 기계 번역하면 라오어로 '대화'가 된다. 아래 말은 번역하지 않고 정해 둔 표현을 쓴다.

/// 번역 파일의 salary_negotiable과 같은 값으로 유지한다.
const Map<String, String> _negotiable = {
  'ko': '협의',
  'en': 'Negotiable',
  'lo': 'ເຈລະຈາໄດ້',
};

/// 띄어쓰기를 빼고 소문자로 바꾼 형태로 적는다.
const Set<String> _negotiablePhrases = {
  '협의',
  '급여협의',
  '협의가능',
  '추후협의',
  '추후결정',
  'negotiable',
  'tbd',
  'tobedetermined',
  'ເຈລະຈາໄດ້',
};

/// 적은 급여가 '협의'라는 뜻이면 세 언어의 정해진 표현을, 아니면 null을 돌려준다.
Map<String, String>? fixedSalaryTriple(String input) {
  final key = input.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  return _negotiablePhrases.contains(key) ? Map<String, String>.of(_negotiable) : null;
}
