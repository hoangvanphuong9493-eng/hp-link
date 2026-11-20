(function (root) {
  'use strict';
  function formula(source, variables = {}) {
    const text = String(source).trim();
    if (!text || text.length > 256) throw new Error('Công thức trống hoặc quá dài');
    let pos = 0, depth = 0;
    function ws() { while (/\s/.test(text[pos] || '') && pos < text.length) pos++; }
    function atom() {
      ws();
      if (++depth > 32) throw new Error('Công thức lồng quá sâu');
      let value;
      if (text[pos] === '(') {
        pos++; value = add(); ws();
        if (text[pos++] !== ')') throw new Error('Thiếu dấu đóng ngoặc');
      } else if (text[pos] === '+' || text[pos] === '-') {
        const sign = text[pos++] === '-' ? -1 : 1; value = sign * atom();
      } else {
        const token = /^(?:\d+(?:\.\d*)?|\.\d+)/.exec(text.slice(pos));
        const name = /^[a-z][a-z0-9_]*/i.exec(text.slice(pos));
        if (token) { pos += token[0].length; value = Number(token[0]); }
        else if (name) {
          pos += name[0].length;
          if (!['w', 'h', 'pt', 'pt_a', 'pt_b'].includes(name[0]) || !Object.prototype.hasOwnProperty.call(variables, name[0])) throw new Error('Biến không hợp lệ: ' + name[0]);
          value = Number(variables[name[0]]);
        } else throw new Error('Ký tự không hợp lệ ở vị trí ' + (pos + 1));
      }
      depth--; return value;
    }
    function mul() {
      let x = atom(); ws();
      while (text[pos] === '*' || text[pos] === '/') {
        const op = text[pos++], y = atom();
        if (op === '/' && y === 0) throw new Error('Không chia được cho 0');
        x = op === '*' ? x * y : x / y; ws();
      }
      return x;
    }
    function add() {
      let x = mul(); ws();
      while (text[pos] === '+' || text[pos] === '-') {
        const op = text[pos++], y = mul(); x = op === '+' ? x + y : x - y; ws();
      }
      return x;
    }
    const value = add(); ws();
    if (pos !== text.length || !Number.isFinite(value)) throw new Error('Công thức không hợp lệ');
    return value;
  }
  function parseRanges(source) {
    const pairs = String(source).split(',').map(s => {
      const match = /^\s*(\d+(?:\.\d+)?)\s*:\s*(\d+)\s*$/.exec(s);
      if (!match || Number(match[1]) <= 0 || Number(match[2]) < 1 || Number(match[2]) > 200) throw new Error('Phạm vi cần dạng 200:1,600:2');
      return [Number(match[1]), Number(match[2])];
    });
    for (let i = 1; i < pairs.length; i++) {
      if (pairs[i][0] <= pairs[i-1][0] || pairs[i][1] < pairs[i-1][1]) throw new Error('Ngưỡng phải tăng; số lượng không được giảm');
    }
    return pairs;
  }
  function layout({ span, thickness, diameter, depth, offset = 50, endOffset = offset, ranges = '100:1,600:2,1200:3,1500:4,2000:5', maxGap = 400 }) {
    const variables = { w: Number(span), h: Number(span), pt: Number(thickness), pt_a: Number(thickness), pt_b: Number(thickness) };
    const width = variables.w, thick = variables.pt, dia = formula(diameter, variables), cut = formula(depth, variables);
    const a = formula(offset, variables), b = formula(endOffset, variables), gap = Number(maxGap);
    if (!(width > 0 && thick > 0 && dia > 0 && cut > 0 && gap > 0 && Number.isFinite(gap))) throw new Error('Kích thước, đường kính, độ sâu và bước tối đa phải lớn hơn 0');
    if (a < 0 || b < 0) throw new Error('Khoảng đầu/cuối vượt chiều dài tiếp xúc');
    if (cut > thick) throw new Error('Độ sâu vượt độ dày tấm — cần xác định gia công xuyên riêng');
    const table = parseRanges(ranges);
    const row = table.find(([limit]) => width <= limit);
    let count = row ? row[1] : Math.max(table[table.length-1][1], Math.ceil((width-a-b)/gap)+1);
    if (count>1 && a+b>=width) throw new Error('Khoảng đầu/cuối vượt chiều dài tiếp xúc');
    if (count > 200) throw new Error('Mô phỏng tối đa 200 vị trí');
    let positions = count === 1 ? [(a + width - b)/2] : Array.from({length: count}, (_,i) => a + i*(width-a-b)/(count-1));
    if (positions.some(p => p < dia/2 || p > width-dia/2)) throw new Error('Lỗ vượt biên theo bán kính');
    if (positions.some((p,i) => i > 0 && p-positions[i-1] < dia)) throw new Error('Các lỗ chồng nhau');
    return { positions, count, diameter: dia, depth: cut, thickness: thick, span: width };
  }
  const api = { formula, parseRanges, layout };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.HPLinkMath = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
