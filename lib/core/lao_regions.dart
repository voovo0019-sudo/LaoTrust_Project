// =============================================================================
// 라오스 지역 기준표: 전국 18곳(수도 비엔티안 + 17개 도) + 비엔티안 수도 9개 구
// 구인 등록 화면과 일자리 탭이 함께 쓴다. 공고에는 아래 id가 저장되므로
// 등록된 뒤에는 id를 바꾸지 않는다(이름은 바꿔도 된다).
// id = 국제 표준 지역 코드(ISO 3166-2), 구는 뒤에 -XXX를 붙인다.
// 라오어 표기는 현지 검수 대상.
// =============================================================================

const Map<String, Map<String, String>> kLaoRegions = {
  'LA-VT': {'ko': '비엔티안 수도', 'en': 'Vientiane Capital', 'lo': 'ນະຄອນຫຼວງວຽງຈັນ'},
  'LA-VT-CHA': {'ko': '찬타부리 구', 'en': 'Chanthabuly District', 'lo': 'ເມືອງຈັນທະບູລີ'},
  'LA-VT-SIK': {'ko': '시코타봉 구', 'en': 'Sikhottabong District', 'lo': 'ເມືອງສີໂຄດຕະບອງ'},
  'LA-VT-XST': {'ko': '싸이세타 구', 'en': 'Xaysetha District', 'lo': 'ເມືອງໄຊເສດຖາ'},
  'LA-VT-SIS': {'ko': '시사타낙 구', 'en': 'Sisattanak District', 'lo': 'ເມືອງສີສັດຕະນາກ'},
  'LA-VT-NAX': {'ko': '나싸이통 구', 'en': 'Naxaithong District', 'lo': 'ເມືອງນາຊາຍທອງ'},
  'LA-VT-XTN': {'ko': '싸이타니 구', 'en': 'Xaythany District', 'lo': 'ເມືອງໄຊທານີ'},
  'LA-VT-HAD': {'ko': '핫싸이퐁 구', 'en': 'Hadxayfong District', 'lo': 'ເມືອງຫາດຊາຍຟອງ'},
  'LA-VT-SAN': {'ko': '상통 구', 'en': 'Sangthong District', 'lo': 'ເມືອງສັງທອງ'},
  'LA-VT-PAK': {'ko': '빡응움 구', 'en': 'Pakngum District', 'lo': 'ເມືອງປາກງື່ມ'},
  'LA-VI': {'ko': '비엔티안 도', 'en': 'Vientiane Province', 'lo': 'ແຂວງວຽງຈັນ'},
  'LA-LP': {'ko': '루앙프라방 도', 'en': 'Luang Prabang', 'lo': 'ແຂວງຫຼວງພະບາງ'},
  'LA-SV': {'ko': '사완나케트 도', 'en': 'Savannakhet', 'lo': 'ແຂວງສະຫວັນນະເຂດ'},
  'LA-CH': {'ko': '참파삭 도', 'en': 'Champasak', 'lo': 'ແຂວງຈຳປາສັກ'},
  'LA-KH': {'ko': '캄무안 도', 'en': 'Khammouane', 'lo': 'ແຂວງຄຳມ່ວນ'},
  'LA-BL': {'ko': '볼리캄싸이 도', 'en': 'Bolikhamxay', 'lo': 'ແຂວງບໍລິຄຳໄຊ'},
  'LA-XS': {'ko': '싸이솜분 도', 'en': 'Xaisomboun', 'lo': 'ແຂວງໄຊສົມບູນ'},
  'LA-XI': {'ko': '씨엥쿠앙 도', 'en': 'Xiangkhouang', 'lo': 'ແຂວງຊຽງຂວາງ'},
  'LA-HO': {'ko': '후아판 도', 'en': 'Houaphanh', 'lo': 'ແຂວງຫົວພັນ'},
  'LA-XA': {'ko': '싸이냐부리 도', 'en': 'Xayaboury', 'lo': 'ແຂວງໄຊຍະບູລີ'},
  'LA-OU': {'ko': '우돔싸이 도', 'en': 'Oudomxay', 'lo': 'ແຂວງອຸດົມໄຊ'},
  'LA-LM': {'ko': '루앙남타 도', 'en': 'Luang Namtha', 'lo': 'ແຂວງຫຼວງນ້ຳທາ'},
  'LA-BK': {'ko': '보깨오 도', 'en': 'Bokeo', 'lo': 'ແຂວງບໍ່ແກ້ວ'},
  'LA-PH': {'ko': '퐁살리 도', 'en': 'Phongsaly', 'lo': 'ແຂວງຜົ້ງສາລີ'},
  'LA-SL': {'ko': '살라완 도', 'en': 'Salavan', 'lo': 'ແຂວງສາລະວັນ'},
  'LA-XE': {'ko': '세콩 도', 'en': 'Sekong', 'lo': 'ແຂວງເຊກອງ'},
  'LA-AT': {'ko': '아타프 도', 'en': 'Attapeu', 'lo': 'ແຂວງອັດຕະປື'},
};

/// 구의 상위 지역 id. 도·수도이면 null.
String? laoRegionParentId(String id) {
  final parts = id.split('-');
  return parts.length == 3 ? '${parts[0]}-${parts[1]}' : null;
}

/// 한 지역의 이름만. 모르는 id는 빈 글자.
String laoRegionName(String id, String lang) {
  final names = kLaoRegions[id];
  return names?[lang] ?? names?['en'] ?? '';
}

/// 상위 지역까지 붙인 이름. 예: 비엔티안 수도 · 시사타낙 구
String laoRegionFullName(String id, String lang) {
  final name = laoRegionName(id, lang);
  final parent = laoRegionParentId(id);
  if (name.isEmpty || parent == null) return name;
  return '${laoRegionName(parent, lang)} · $name';
}

/// 고른 지역에 공고가 속하는지. 수도를 고르면 그 안의 구도 포함한다.
bool laoRegionMatches(String? jobRegionId, String selectedId) {
  if (jobRegionId == null || jobRegionId.isEmpty) return false;
  return jobRegionId == selectedId || laoRegionParentId(jobRegionId) == selectedId;
}
