class_name Josa
extends RefCounted
## 한국어 조사 고르기 — 「돌미꾸리 을(를)」 대신 「돌미꾸리를」 처럼 이름 끝 받침에 맞춰 붙여요.
## 이름 끝의 「(이름 미정)」「(가칭)」 같은 괄호는 건너뛰고 그 앞 글자로 판단해요.
## 받침을 알 수 없는 글자(기호 등)로 끝나면 예전처럼 「을(를)」 을 그대로 붙여요.

## 숫자를 읽었을 때 받침이 있는지 (0 영, 1 일, 3 삼, 6 육, 7 칠, 8 팔 → 있음 / ㄹ 받침은 1·7·8)
const _DIGIT_FINAL := {"0": 1, "1": 2, "2": 0, "3": 1, "4": 0, "5": 0, "6": 1, "7": 2, "8": 2, "9": 0}
## 영어 글자 이름의 받침 (L 엘·R 알 → ㄹ, M 엠·N 엔 → 있음)
const _LATIN_FINAL := {"L": 2, "R": 2, "M": 1, "N": 1}


## 끝 글자의 받침: -1 모름, 0 없음, 1 있음(ㄹ 아님), 2 ㄹ 받침
static func final_kind(word: String) -> int:
	var w := word.strip_edges()
	# 끝의 괄호 덧말 「… (가칭)」 은 건너뛰어요
	while w.ends_with(")") and w.rfind("(") > 0:
		w = w.substr(0, w.rfind("(")).strip_edges()
	if w.is_empty():
		return -1
	var c := w.unicode_at(w.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3:
		var jong := (c - 0xAC00) % 28
		if jong == 0:
			return 0
		return 2 if jong == 8 else 1
	var ch := w.right(1).to_upper()
	if _DIGIT_FINAL.has(ch):
		return int(_DIGIT_FINAL[ch])
	if ch >= "A" and ch <= "Z":
		return int(_LATIN_FINAL.get(ch, 0))
	return -1


## word 뒤에 조사를 붙여 돌려줘요. with_final: 받침 있을 때(을·이·은·과·으로), without: 없을 때(를·가·는·와·로)
static func attach(word: String, with_final: String, without: String) -> String:
	var k := final_kind(word)
	if k < 0:
		if with_final == "과":
			return "%s 와(과)" % word   # 예전 글과 같은 순서
		return "%s %s(%s)" % [word, with_final, without]
	# 「으로/로」 는 ㄹ 받침이면 「로」
	if with_final == "으로" and k == 2:
		return word + without
	return word + (with_final if k > 0 else without)


static func eul(word: String) -> String:
	return attach(word, "을", "를")


static func eun(word: String) -> String:
	return attach(word, "은", "는")


static func i(word: String) -> String:
	return attach(word, "이", "가")


static func wa(word: String) -> String:
	return attach(word, "과", "와")


## 「뿌리 흙이에요」·「반짝이 모래예요」 (받침을 모르면 「이에요」)
static func ieyo(word: String) -> String:
	var k := final_kind(word)
	return word + ("예요" if k == 0 else "이에요")
