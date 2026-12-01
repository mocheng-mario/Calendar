// 四时版画 · Calendar 自定义主题
// 调色顺序：纸底、深墨、主版印色、套印色。
const palettes = {
  vermilion: {
    light: ["#F8ECD8", "#733D30", "#B44633", "#C09050"],
    dark: ["#232B37", "#E9BF9D", "#A95246", "#BD9468"]
  },
  willow: {
    light: ["#F4EFE0", "#3C5945", "#6E8664", "#B47B64"],
    dark: ["#222E32", "#CFD5A6", "#627F70", "#B08C71"]
  },
  tide: {
    light: ["#F2EDDE", "#354D63", "#4C7790", "#A98050"],
    dark: ["#222C3B", "#D5BA95", "#57738C", "#B49973"]
  },
  wheat: {
    light: ["#F7EDD8", "#67513A", "#AA7F47", "#8A8060"],
    dark: ["#2D2B34", "#E4C397", "#97764E", "#A78E68"]
  },
  maple: {
    light: ["#F7EBDA", "#763D2B", "#A75A42", "#AD8546"],
    dark: ["#2E2A36", "#EBC29D", "#995E4D", "#B18B62"]
  },
  frost: {
    light: ["#F1EEE4", "#4B5669", "#6A7F90", "#AC9574"],
    dark: ["#232D3D", "#DFBE97", "#59758B", "#B39775"]
  }
};

const turn = Math.PI * 2;

function seed(index, salt) {
  const value = Math.sin(index * 91.57 + salt * 109.93) * 12593.381;
  return value - Math.floor(value);
}

function dot(ctx, x, y, radius) {
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, turn);
  ctx.fill();
}

function polygon(ctx, points) {
  ctx.beginPath();
  ctx.moveTo(...points[0]);
  for (const point of points.slice(1)) ctx.lineTo(...point);
  ctx.closePath();
}

function grain(ctx, w, h, ink, count) {
  ctx.save();
  ctx.strokeStyle = ink;
  ctx.globalAlpha = 0.17;
  ctx.lineWidth = 0.55;
  ctx.beginPath();
  for (let i = 0; i < count; i++) {
    const x = seed(i, 1) * w;
    const y = seed(i, 2) * h;
    ctx.moveTo(x, y);
    ctx.lineTo(x + 1 + seed(i, 3) * 3, y + seed(i, 4) * 2 - 1);
  }
  ctx.stroke();
  ctx.restore();
}

function sealMotif(ctx, mark) {
  ctx.beginPath();
  if (mark === "wave") {
    ctx.moveTo(-5, 2);
    ctx.bezierCurveTo(-2, 4, -2, -3, 1, -2);
    ctx.quadraticCurveTo(4, -2, 5, 0);
    ctx.moveTo(-4, 4);
    ctx.quadraticCurveTo(0, 0, 4, 2);
  } else if (mark === "flake") {
    for (let i = 0; i < 3; i++) {
      const angle = turn * i / 6;
      const x = Math.cos(angle) * 4.9;
      const y = Math.sin(angle) * 4.9;
      ctx.moveTo(-x, -y);
      ctx.lineTo(x, y);
    }
  } else if (mark === "sun") {
    ctx.arc(0, -0.8, 3.0, 0, turn);
    ctx.moveTo(-5, 3);
    ctx.lineTo(5, 3);
  } else if (mark === "leaf") {
    ctx.moveTo(-4, 4);
    ctx.quadraticCurveTo(-5, -3, 4, -4);
    ctx.quadraticCurveTo(4, 3, -4, 4);
    ctx.lineTo(2, -2);
  } else {
    for (let i = 0; i < 4; i++) {
      const angle = turn * i / 4 + Math.PI / 4;
      const x = Math.cos(angle) * 2.9;
      const y = Math.sin(angle) * 2.9;
      ctx.moveTo(x + 1.55, y);
      ctx.arc(x, y, 1.55, 0, turn);
    }
  }
  ctx.stroke();
}

function dateStamp({ ctx, width, height }, look, mark) {
  const { paper, ink, pigment, accent, dark } = look;
  ctx.fillStyle = paper;
  ctx.fillRect(0, 0, width, height);
  grain(ctx, width, height, ink, 18);

  const edge = Math.min(width, height);
  ctx.translate(width - edge * 0.185, height - edge * 0.185);
  ctx.scale(edge / 58, edge / 58);
  ctx.rotate(-0.12);
  ctx.globalAlpha = 0.45;
  ctx.fillStyle = accent;
  ctx.fillRect(-5.6, -5.8, 13.1, 13.1);
  ctx.globalAlpha = dark ? 0.94 : 0.83;
  ctx.fillStyle = pigment;
  ctx.fillRect(-7.5, -7.0, 13.1, 13.1);
  ctx.lineWidth = 0.85;
  ctx.strokeStyle = dark ? "#F2DBC2" : "#F9F0DC";
  sealMotif(ctx, mark);
}

function cornerMarks({ ctx, w, h, ink, accent }) {
  ctx.save();
  ctx.globalAlpha = 0.34;
  ctx.strokeStyle = ink;
  ctx.lineWidth = 0.75;
  ctx.strokeRect(7.5, 7.5, w - 15, h - 15);
  ctx.strokeStyle = accent;
  ctx.lineWidth = 1.3;
  for (const [x, y, sx, sy] of [[12, 12, 1, 1], [w - 12, 12, -1, 1],
                               [12, h - 12, 1, -1], [w - 12, h - 12, -1, -1]]) {
    ctx.beginPath();
    ctx.moveTo(x, y + sy * 15);
    ctx.lineTo(x, y);
    ctx.lineTo(x + sx * 15, y);
    ctx.stroke();
  }
  ctx.restore();
}

function monthPrint({ ctx, width, height, time }, look, paint) {
  const scale = Math.min(width, height) / 320;
  const w = width / scale;
  const h = height / scale;
  ctx.scale(scale, scale);
  ctx.fillStyle = look.paper;
  ctx.fillRect(0, 0, w, h);
  const frame = { ctx, w, h, time, ...look };
  ctx.save();
  paint(frame);
  ctx.restore();

  // 套印主体靠近边角，中间留给月历日期和农历文字。
  const margin = ctx.createLinearGradient(0, 0, w, 0);
  margin.addColorStop(0, look.paper + "25");
  margin.addColorStop(0.48, look.paper + "94");
  margin.addColorStop(0.79, look.paper + (look.dark ? "6A" : "4D"));
  margin.addColorStop(1, look.paper + "30");
  ctx.fillStyle = margin;
  ctx.fillRect(0, 0, w, h);
  cornerMarks(frame);
  grain(ctx, w, h, look.ink, 145);
}

function mountains({ ctx, w, h, paper, pigment, accent }, height) {
  const ridge = [[0, 0.72], [0.16, 0.34], [0.27, 0.71], [0.44, 0.84], [0.64, 0.40],
                 [0.76, 0.53], [0.88, 0.10], [1, 0.50]];
  for (let layer = 0; layer < 2; layer++) {
    const size = height * (layer === 0 ? 1 : 0.57);
    const points = ridge.map(([x, y]) => [w * (layer === 0 ? x : 1 - x), h - size * (1 - y) - 9]);
    points.push([layer === 0 ? w : 0, h], [layer === 0 ? 0 : w, h]);
    polygon(ctx, points);
    ctx.fillStyle = layer === 0 ? pigment : accent;
    ctx.globalAlpha = layer === 0 ? 0.50 : 0.29;
    ctx.fill();
  }
  ctx.globalAlpha = 0.58;
  ctx.strokeStyle = paper;
  ctx.lineWidth = 1.1;
  ctx.beginPath();
  for (const [x, y] of ridge.slice(1, -1)) {
    const top = h - height * (1 - y) - 9;
    ctx.moveTo(w * x + 2, top + 4);
    ctx.lineTo(w * x + 22, top + height * 0.19);
    ctx.moveTo(w * x + 3, top + 8);
    ctx.lineTo(w * x + 15, top + height * 0.17);
  }
  ctx.stroke();
}

function rosette(ctx, radius, petals, color) {
  ctx.fillStyle = color;
  for (let i = 0; i < petals; i++) {
    ctx.rotate(turn / petals);
    ctx.beginPath();
    ctx.moveTo(0, -radius * 0.19);
    ctx.bezierCurveTo(radius * 0.39, -radius * 0.44, radius * 0.17, -radius * 0.78, 0, -radius);
    ctx.bezierCurveTo(-radius * 0.17, -radius * 0.78, -radius * 0.39, -radius * 0.44, 0, -radius * 0.19);
    ctx.fill();
  }
}

function windowFlower(petals) {
  return (frame) => {
    const { ctx, w, h, time, paper, pigment, accent } = frame;
    const size = Math.min(60, w * 0.135);
    ctx.translate(w * 0.80, h * 0.27);
    ctx.globalAlpha = 0.45;
    ctx.strokeStyle = accent;
    ctx.lineWidth = 2;
    ctx.strokeRect(-size * 1.12, -size * 1.12, size * 2.24, size * 2.24);
    ctx.strokeRect(-size, -size, size * 2, size * 2);
    ctx.rotate(Math.PI / 8);
    ctx.globalAlpha = 0.62;
    rosette(ctx, size * (0.91 + 0.08 * Math.sin(time * 0.88)), petals, accent);
    ctx.rotate(Math.PI / petals);
    ctx.globalAlpha = 0.92;
    rosette(ctx, size * (0.82 + 0.15 * Math.sin(time * 0.88 + 0.85)), petals, pigment);
    ctx.fillStyle = pigment;
    dot(ctx, 0, 0, size * 0.25);
    ctx.fillStyle = paper;
    rosette(ctx, size * 0.22, 5, paper);
  };
}

function lanterns({ ctx, w, h, time, paper, pigment, accent, ink }) {
  for (const [i, [x, y, scale]] of [[0.67, 0.19, 0.74], [0.83, 0.29, 1.0], [0.95, 0.13, 0.66]].entries()) {
    const sway = Math.sin(time * 0.62 + i * 1.6);
    ctx.save();
    ctx.translate(w * x, h * y);
    ctx.scale(scale, scale);
    ctx.rotate(sway * 0.095);
    ctx.strokeStyle = ink;
    ctx.globalAlpha = 0.54;
    ctx.beginPath();
    ctx.moveTo(0, -h * y / scale);
    ctx.lineTo(0, -27);
    ctx.moveTo(0, 25);
    ctx.lineTo(sway * 4, 39);
    ctx.stroke();
    polygon(ctx, [[-28, -13], [-13, -24], [13, -24], [28, -13], [28, 11], [13, 24], [-13, 24], [-28, 11]]);
    ctx.globalAlpha = 0.89;
    ctx.fillStyle = pigment;
    ctx.fill();
    ctx.strokeStyle = paper;
    ctx.lineWidth = 1.4;
    ctx.stroke();
    ctx.fillStyle = accent;
    ctx.fillRect(-13, -25, 26, 5);
    ctx.fillRect(-13, 20, 26, 5);
    ctx.globalAlpha = 0.58;
    ctx.strokeStyle = paper;
    ctx.beginPath();
    for (const x of [-17, -8, 8, 17]) {
      ctx.moveTo(x * 0.50, -19);
      ctx.quadraticCurveTo(x * 1.46, 0, x * 0.50, 19);
    }
    ctx.stroke();
    ctx.restore();
  }
}

function waves({ ctx, w, h, time, pigment, accent, paper }, level) {
  for (let i = 0; i < 5; i++) {
    const y = h * level + i * 14;
    const drift = Math.sin(time * 0.76 + i * 0.41) * 8;
    ctx.beginPath();
    ctx.moveTo(w * (0.17 + i * 0.045), y + 10);
    ctx.bezierCurveTo(w * 0.50, y + 34, w * 0.67, y - 43 + drift, w, y - 19 + drift);
    ctx.bezierCurveTo(w * 0.80, y - 13 + drift, w * 0.61, y + 31, w * (0.17 + i * 0.045), y + 10);
    ctx.closePath();
    ctx.fillStyle = i % 3 === 2 ? accent : pigment;
    ctx.globalAlpha = 0.77 - i * 0.075;
    ctx.fill();
    ctx.strokeStyle = paper;
    ctx.lineWidth = 0.75;
    ctx.stroke();
  }
}

function dragonBoat(frame) {
  const { ctx, w, h, time, pigment, accent, paper, ink } = frame;
  waves(frame, 0.77);
  ctx.translate(w * 0.75 + Math.sin(time * 0.44) * 14, h * 0.76 + Math.sin(time * 1.25) * 4);
  ctx.globalAlpha = 0.86;
  ctx.fillStyle = pigment;
  polygon(ctx, [[-68, -14], [-46, -4], [32, -8], [48, -25], [57, -35],
                [77, -32], [66, -20], [59, -9], [39, 13], [-39, 14], [-57, 4]]);
  ctx.fill();
  ctx.strokeStyle = accent;
  ctx.lineWidth = 2;
  ctx.stroke();
  ctx.fillStyle = paper;
  dot(ctx, 66, -28, 1.9);
  ctx.strokeStyle = ink;
  ctx.lineWidth = 1.4;
  for (let i = 0; i < 7; i++) {
    const x = -37 + i * 11;
    const sway = Math.sin(time * 1.7 + i * 0.24) * 6;
    ctx.beginPath();
    ctx.moveTo(x, -8);
    ctx.lineTo(x - 8 + sway, 20);
    ctx.stroke();
  }
}

function diskScene(isMoon) {
  return (frame) => {
    const { ctx, w, h, time, paper, pigment, accent } = frame;
    const x = w * 0.77;
    const y = h * 0.29;
    const radius = isMoon ? 46 : 35;
    ctx.globalAlpha = 0.23;
    ctx.fillStyle = pigment;
    dot(ctx, x + 4, y + 4, radius);
    ctx.globalAlpha = 0.77;
    ctx.fillStyle = accent;
    dot(ctx, x, y, radius);
    ctx.globalAlpha = 0.46;
    ctx.strokeStyle = paper;
    ctx.lineWidth = 1.1;
    ctx.beginPath();
    for (let i = 0; i < 6; i++) {
      const dy = i * 6 - 12;
      const inset = Math.sqrt(radius * radius - dy * dy);
      ctx.moveTo(x - inset + 5, y + dy);
      ctx.lineTo(x + inset - 5, y + dy + Math.sin(time * 0.48 + i) * 2);
    }
    ctx.stroke();
    mountains(frame, isMoon ? 119 : 93);
  };
}

function rain(count) {
  return (frame) => {
    const { ctx, w, h, time, pigment, accent } = frame;
    mountains(frame, 94);
    ctx.lineWidth = 0.95;
    for (let i = 0; i < count; i++) {
      const phase = (seed(i, 6) + time * (0.17 + seed(i, 7) * 0.22)) % 1;
      const x = w * (0.16 + seed(i, 8) * 0.85) - phase * 31;
      const y = phase * (h + 28) - 14;
      ctx.globalAlpha = 0.58 * Math.sin(Math.PI * phase);
      ctx.strokeStyle = i % 4 === 0 ? accent : pigment;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + 5, y - 7 - seed(i, 9) * 15);
      ctx.stroke();
    }
  };
}

function stems(kind, count) {
  return ({ ctx, w, h, time, paper, ink, pigment, accent }) => {
    for (let i = 0; i < count; i++) {
      const x = w * (0.56 + seed(i, 11) * 0.44);
      const length = 39 + seed(i, 12) * 111;
      const sway = 19 + Math.sin(time * 0.71 + i * 0.78) * 8;
      const top = h - length;
      ctx.save();
      ctx.globalAlpha = 0.54 + seed(i, 14) * 0.28;
      ctx.strokeStyle = pigment;
      ctx.lineWidth = 1.25;
      ctx.beginPath();
      ctx.moveTo(x + 18, h + 7);
      ctx.quadraticCurveTo(x + 10, top + length * 0.42, x - sway, top);
      ctx.stroke();

      ctx.translate(x - sway, top);
      ctx.rotate(-0.28 + sway * 0.012);
      if (kind === "flower") {
        rosette(ctx, 8 + seed(i, 13) * 6, 5, i % 2 ? pigment : accent);
        ctx.fillStyle = accent;
        dot(ctx, 0, 0, 2.0);
      } else {
        const leaves = kind === "grain" ? 4 : 2;
        ctx.fillStyle = i % 2 ? pigment : accent;
        for (let j = 0; j < leaves; j++) {
          const y = j * 6;
          polygon(ctx, [[0, y + 5], [-8, y], [-10, y - 5], [-3, y - 3], [0, y],
                        [6, y - 6], [10, y - 5], [6, y + 1]]);
          ctx.fill();
        }
        ctx.strokeStyle = kind === "grain" ? paper : ink;
        ctx.lineWidth = 0.75;
        ctx.beginPath();
        ctx.moveTo(0, -3);
        ctx.lineTo(0, leaves * 6);
        ctx.stroke();
      }
      ctx.restore();
    }
  };
}

function mapleLeaves(count) {
  return (frame) => {
    const { ctx, w, h, time, pigment, accent, paper } = frame;
    mountains(frame, 96);
    for (let i = 0; i < count; i++) {
      const phase = (seed(i, 16) + time * (0.045 + seed(i, 17) * 0.055)) % 1;
      const x = w * (0.60 + seed(i, 18) * 0.42) - phase * 50;
      const y = phase * (h + 32) - 16;
      const size = 0.45 + seed(i, 19) * 0.83;
      ctx.save();
      ctx.globalAlpha = 0.81 * Math.sin(Math.PI * phase);
      ctx.translate(x, y);
      ctx.scale(size, size);
      ctx.rotate(i + phase * 2.3);
      polygon(ctx, [[0, 10], [-12, 4], [-7, 2], [-11, -8], [-3, -5], [0, -13],
                    [3, -5], [11, -8], [7, 2], [12, 4]]);
      ctx.fillStyle = i % 2 ? accent : pigment;
      ctx.fill();
      ctx.strokeStyle = paper;
      ctx.lineWidth = 0.9;
      ctx.beginPath();
      ctx.moveTo(0, 12);
      ctx.lineTo(0, -7);
      ctx.stroke();
      ctx.restore();
    }
  };
}

function winter(count) {
  return (frame) => {
    const { ctx, w, h, time, dark, paper, pigment, accent } = frame;
    mountains(frame, 147);
    ctx.save();
    ctx.translate(w, h * 0.72);
    ctx.rotate(0.36 + 0.04 * Math.sin(time * 0.48));
    ctx.strokeStyle = pigment;
    ctx.lineWidth = 5.5;
    ctx.globalAlpha = 0.72;
    ctx.beginPath();
    ctx.moveTo(8, 9);
    ctx.bezierCurveTo(-27, -14, -62, -28, -101, -34);
    ctx.stroke();
    for (let twig = 0; twig < 5; twig++) {
      const x = -twig * 18 - 15;
      const y = -twig * 6 - 10;
      polygon(ctx, [[x + 12, y + 5], [x + 6, y - 12], [x - 11, y - 26],
                    [x - 34, y - 29], [x - 21, y - 14], [x - 26, y - 10], [x - 11, y - 7]]);
      ctx.fillStyle = pigment;
      ctx.fill();
      ctx.strokeStyle = dark ? accent : paper;
      ctx.lineWidth = 2.2;
      ctx.beginPath();
      ctx.moveTo(x - 32, y - 29);
      ctx.lineTo(x - 14, y - 27);
      ctx.lineTo(x - 7, y - 23);
      ctx.stroke();
    }
    ctx.restore();
    ctx.fillStyle = dark ? "#DFCAB3" : pigment;
    for (let i = 0; i < count; i++) {
      const phase = (seed(i, 21) + time * (0.032 + seed(i, 22) * 0.07)) % 1;
      const x = (seed(i, 23) * 1.06 - 0.03) * w + 12 * Math.sin(time * 0.51 + i);
      const y = phase * (h + 20) - 10;
      ctx.globalAlpha = 0.62 * Math.sin(Math.PI * phase);
      dot(ctx, x, y, 0.68 + seed(i, 24) * 1.5);
    }
  };
}

function banners({ ctx, w, h, time, pigment, accent, paper }) {
  for (let i = 0; i < 3; i++) {
    const x = w * (0.66 + i * 0.16);
    const y = h * (0.20 + i % 2 * 0.083);
    const drift = Math.sin(time * 0.62 + i) * 8;
    ctx.globalAlpha = 0.72;
    ctx.strokeStyle = accent;
    ctx.lineWidth = 1.15;
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, y);
    ctx.stroke();
    polygon(ctx, [[x - 20, y - 9], [x + 20, y - 7], [x + 17 + drift, y + 43],
                  [x + drift, y + 61], [x - 17 + drift, y + 46]]);
    ctx.fillStyle = pigment;
    ctx.fill();
    ctx.strokeStyle = paper;
    ctx.stroke();
    ctx.fillStyle = accent;
    dot(ctx, x + drift * 0.53, y + 18, 7.5);
  }
}

function theme({ appearance }) {
  const dark = appearance === "dark";

  function style(palette, icon, mark, paint) {
    const [paper, ink, pigment, accent] = palette[appearance];
    const look = { paper, ink, pigment, accent, dark };
    return {
      cell: {
        // 深色外观下，App 的「今天」用浅底，日期副标题沿用 App 配色。
        subtitleColor: dark ? undefined : ink,
        background: (frame) => {
          if (frame.width >= 240 && frame.height >= 180) {
            monthPrint(frame, look, paint);
            return;
          }
          dateStamp(frame, look, mark);
          return frame.finished;
        }
      },
      badge: { icon, color: ink }
    };
  }

  const { vermilion, willow, tide, wheat, maple, frost } = palettes;
  const river = (frame) => waves(frame, 0.73);
  const sun = diskScene(false);
  return {
    version: 1,
    festivals: {
      newYearsDay:        style(wheat, "sparkles", "sun", sun),
      springFestival:     style(vermilion, "sparkles", "flower", windowFlower(12)),
      springFestivalEve:  style(vermilion, "flame.fill", "flower", windowFlower(8)),
      lanternFestival:    style(vermilion, "sparkles", "flower", lanterns),
      qingming:          style(willow, "cloud.rain", "wave", rain(20)),
      laborDay:          style(wheat, "leaf.fill", "leaf", stems("grain", 13)),
      dragonBoatFestival: style(tide, "leaf.fill", "wave", dragonBoat),
      midAutumnFestival:  style(tide, "moon.stars.fill", "sun", diskScene(true)),
      nationalDay:       style(vermilion, "flag.fill", "sun", banners)
    },
    solarTerms: {
      minorCold:           style(frost, "snowflake", "flake", winter(18)),
      majorCold:           style(frost, "wind", "flake", winter(30)),
      startOfSpring:       style(willow, "leaf", "leaf", stems("leaf", 7)),
      rainWater:           style(tide, "drop", "wave", rain(17)),
      awakeningOfInsects: style(tide, "bolt.fill", "wave", rain(25)),
      springEquinox:      style(willow, "sun.max", "flower", stems("flower", 10)),
      qingming:           style(willow, "cloud.rain", "wave", rain(20)),
      grainRain:          style(willow, "cloud.rain", "wave", rain(29)),
      startOfSummer:      style(willow, "sun.max", "flower", stems("flower", 13)),
      grainFull:          style(wheat, "leaf", "leaf", stems("grain", 8)),
      grainInEar:         style(wheat, "leaf.fill", "leaf", stems("grain", 15)),
      summerSolstice:     style(wheat, "sun.max", "sun", sun),
      minorHeat:          style(tide, "sun.max", "wave", river),
      majorHeat:          style(maple, "flame.fill", "sun", sun),
      startOfAutumn:      style(wheat, "leaf", "leaf", mapleLeaves(8)),
      endOfHeat:          style(willow, "wind", "wave", river),
      whiteDew:           style(willow, "drop", "leaf", rain(10)),
      autumnEquinox:      style(maple, "leaf.fill", "leaf", mapleLeaves(16)),
      coldDew:            style(tide, "drop", "wave", rain(13)),
      frostDescent:       style(maple, "sparkles", "flake", mapleLeaves(19)),
      startOfWinter:      style(tide, "wind", "flake", winter(9)),
      xiaoxue:            style(frost, "snowflake", "flake", winter(15)),
      majorSnow:          style(frost, "snowflake", "flake", winter(39)),
      winterSolstice:     style(frost, "sun.max", "sun", sun)
    },
    schedules: [
      // 在此插入日程规则
    ]
  };
}
