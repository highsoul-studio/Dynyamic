// 캐릭터 설계표. 털색(coats)만 바꾸면 변형, 윤곽(top)을 바꾸면 새 캐릭터. 윤곽은 200x200 칸(바닥 188)에 그린다
// act: 5분 전 연기(play.js), hat: 머리 꼭대기 y, own: 그 캐릭터만 쓰는 소품, bg: 배경을 「캐릭터 색」으로 두었을 때의 [짙은 색, 밝은 색]
// 이름은 strings.json (c_<id>, coat_<id>_<번호>, i_<id>, b_<id>), 고를 수 있는 값의 목록은 Sources/Core.swift 에도 있다
const BODY = 'C171 118 153 128 141 132C149 146 153 163 149 178C147 189 127 189 123 181C115 184 88 184 80 181C76 190 54 189 53 178C50 162 53 146 61 132C46 127 33 117 32 100Z', EGG = 'C171 118 153 128 141 132C152 146 156 166 144 176C128 185 74 185 58 176C46 166 50 146 61 132C46 127 33 117 32 100Z';
const LOW = 'M20 104C46 90 64 105 78 105C90 98 112 98 124 105C138 105 156 90 182 104L182 131L128 135C140 150 140 170 130 184L72 184C62 170 62 150 74 135L20 131Z', BELLY = 'M72 150C78 138 124 138 130 150C136 168 128 180 101 180C74 180 66 168 72 150Z';
const CAST = {
  cat: { own: ['bell', 'yarn', 'fish', 'mouse', 'box'], bg: ['#2c5fa6', '#a9dcf5'], act: 'push', eye: 'half', mouth: 'w', nose: 'dark', tail: 'long', hat: 35, top: 'M32 100C31 86 38 72 50 62C44 44 41 27 48 20C56 17 70 29 80 37C93 33 110 33 122 37C131 27 147 16 153 20C159 27 156 46 150 62C163 72 170 86 168 101' + BODY,
    patch: [['M30 70C44 44 41 27 48 10C56 10 70 24 82 32C86 50 74 68 50 72Z', 'b'], ['M120 32C131 22 147 10 158 12C164 27 160 50 154 66C140 66 124 54 120 32Z', 'c']],
    coats: [{ a: '#fffaf0', b: '#f2a65a', c: '#8b7b78', i: '#ffb3a8' }, { a: '#f8bd70', b: '#e2913f', c: '#e2913f', i: '#ffd2b0' }, { a: '#b9bdcb', b: '#868ca0', c: '#868ca0', i: '#ffc0c0' }] },
  dog: { own: ['furoshiki', 'bone', 'propeller', 'ball', 'frisbee'], bg: ['#3d52a0', '#b4c6f7'], act: 'heli', eye: 'dot', mouth: 'smile', nose: 'big', tail: 'roll', hat: 41, top: 'M32 100C29 84 36 76 48 66C44 46 47 31 55 30C64 31 72 38 78 44C92 38 110 38 123 44C129 38 138 31 147 30C155 32 158 47 154 66C166 76 171 86 169 101' + BODY,
    patch: [[LOW, 'm'], ['M69 75a7 4.500 0 1 0 14 0a7 4.500 0 1 0 -14 0', 'm'], ['M118 75a7 4.500 0 1 0 14 0a7 4.500 0 1 0 -14 0', 'm']],
    coats: [{ a: '#f0a860', m: '#fffaf0', i: '#fff0d8' }, { a: '#6d6270', m: '#fbe6cc', i: '#f0c8a0' }, { a: '#fbe3bd', m: '#fffdf8', i: '#ffd0b8' }] },
  rabbit: { own: ['carrot', 'clover', 'cape', 'moon', 'strawberry'], bg: ['#6b4593', '#f2bfe0'], act: 'stomp', eye: 'dot', mouth: 'tooth', nose: 'y', tail: 'ball', hat: 50, top: 'M32 100C33 84 49 69 68 62C56 40 52 12 64 7C78 4 86 30 88 52C95 50 104 50 111 52C114 34 124 18 140 22C158 27 168 48 163 60C158 68 147 56 141 50C137 53 134 57 133 60C152 68 167 84 168 101' + BODY,
    patch: [['M72 50C67 34 64 19 69 16C75 18 79 36 80 52Z', 'i']],
    coats: [{ a: '#ffffff', i: '#ffb0b4' }, { a: '#c3c3d1', i: '#ffc3cb' }, { a: '#b98a6c', i: '#f3c3a8' }] },
  bear: { own: ['bee', 'nightcap', 'acorn', 'honey', 'mushroom'], bg: ['#2f6e4e', '#cfe8ae'], act: 'doze', eye: 'dot', mouth: 'flat', nose: 'big', tail: '', hat: 37, top: 'M32 100C31 84 37 70 46 60C34 52 33 34 46 29C58 25 69 31 72 41C88 34 112 34 128 41C131 31 142 25 154 29C167 34 166 52 154 60C163 70 169 84 168 101' + BODY,
    patch: [['M44 50C40 42 44 35 51 35C58 35 62 40 62 46C56 48 50 50 44 50Z', 'i'], ['M156 50C160 42 156 35 149 35C142 35 138 40 138 46C144 48 150 50 156 50Z', 'i'], ['M76 111C76 98 88 95 100 95C113 95 125 98 125 111C125 122 114 126 100 126C87 126 76 122 76 111Z', 'm'], [BELLY, 'm']],
    coats: [{ a: '#b07a52', m: '#f3d3a6', i: '#e9b48c' }, { a: '#fdf8ee', m: '#fff', i: '#ffd3c4' }, { a: '#f0bf62', m: '#fff0cc', i: '#ffdf9e' }] },
  duck: { own: ['tube', 'rainhat', 'snorkel', 'boat', 'sailor'], bg: ['#256a96', '#aee9f2'], act: 'quack', eye: 'dot', mouth: 'beak', nose: '', tail: '', hat: 38, orange: 1, top: 'M32 100C32 66 60 40 95 38C93 31 89 25 93 21C99 22 102 27 102 32C105 25 111 22 116 25C114 31 110 35 107 38C142 41 167 66 168 101' + EGG,
    patch: [['M10 0H190V134C150 142 50 142 10 134Z', 'n']],
    coats: [{ a: '#fffdf6', n: '#fffdf6' }, { a: '#ffd95e', n: '#ffd95e' }, { a: '#d9c7b0', n: '#4f9b7a' }] }
};
const ITEMS = ['none', 'scarf', 'bowtie', 'glasses', 'shades', 'headphone', 'ribbon', 'flower', 'sprout', 'crown', 'party', 'santa'];   // 누구나 쓰는 소품
