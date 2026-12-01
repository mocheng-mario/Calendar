// 桌上四季 · Calendar 自定义主题
// 纸底、文字、台面、台座侧面、阴影、点缀、植物。
const palettes = {
  spring: {
    light: ["#F0F7F0", "#285C4D", "#CBE5BA", "#A1C7A5", "#749E8A", "#F3ADC1", "#78AA79"],
    dark: ["#202E34", "#BEE5B9", "#456B60", "#365A55", "#284641", "#C68D9E", "#6D9D75"]
  },
  summer: {
    light: ["#EBF8FA", "#23566E", "#B7E3DF", "#85C1C5", "#639CAD", "#FFC282", "#68AC94"],
    dark: ["#1D2C3A", "#BAE9EC", "#3F6470", "#344F61", "#293E53", "#DEA27D", "#5D9D91"]
  },
  autumn: {
    light: ["#FFF0DD", "#743E29", "#F6D6A6", "#DBA878", "#BB8766", "#E8875D", "#BA8056"],
    dark: ["#2F2934", "#F0C6A4", "#745751", "#5E4142", "#492F3A", "#E09A72", "#A87359"]
  },
  winter: {
    light: ["#EDF4FA", "#354C69", "#F4F7FA", "#ADC8DB", "#85A5BD", "#E6A161", "#55817D"],
    dark: ["#20293C", "#CBDFFA", "#546C89", "#3C5670", "#30445E", "#EAAE70", "#648B94"]
  },
  festival: {
    light: ["#FFF1E9", "#813C40", "#F4C9B8", "#DCA897", "#B4787B", "#F7BC65", "#BC616A"],
    dark: ["#302838", "#FFD3BB", "#6C4D5A", "#533C50", "#3E2D40", "#E7A75F", "#A96872"]
  }
};

const turn = Math.PI * 2;

function project(x, y, z) {
  return [(x - y) * 0.87, (x + y) * 0.43 - z];
}

function face(ctx, points, color) {
  ctx.beginPath();
  for (const [i, point] of points.entries()) {
    const [x, y] = project(...point);
    if (i === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.closePath();
  ctx.fillStyle = color;
  ctx.fill();
}

function beam(ctx, start, end, color, width) {
  ctx.beginPath();
  ctx.moveTo(...project(...start));
  ctx.lineTo(...project(...end));
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke();
}

function box(ctx, x, y, z, width, depth, height, [top, left, right]) {
  const x2 = x + width;
  const y2 = y + depth;
  const z2 = z + height;
  face(ctx, [[x, y2, z], [x2, y2, z], [x2, y2, z2], [x, y2, z2]], left);
  face(ctx, [[x2, y, z], [x2, y2, z], [x2, y2, z2], [x2, y, z2]], right);
  face(ctx, [[x, y, z2], [x2, y, z2], [x2, y2, z2], [x, y2, z2]], top);
}

function mound(ctx, x, y, z, size, height, [top, left, right]) {
  const tip = [x, y, z + height];
  const front = [x + size, y + size, z];
  face(ctx, [[x - size, y - size, z], [x + size, y - size, z], tip], top);
  face(ctx, [[x - size, y + size, z], front, tip], left);
  face(ctx, [[x + size, y - size, z], front, tip], right);
}

function shadow(ctx, x, y, rx, ry, color, opacity) {
  ctx.save();
  ctx.globalAlpha *= opacity;
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.ellipse(x, y, rx, ry, 0, 0, turn);
  ctx.fill();
  ctx.restore();
}

function modelBase(ctx, look, top = look.surface) {
  shadow(ctx, 0, 18, 118, 55, look.shadow, look.dark ? 0.42 : 0.22);
  box(ctx, -75, -65, -12, 150, 130, 12, [top, look.edge, look.shadow]);
  beam(ctx, [-75, 65, -3], [75, 65, -3], look.surface, 0.7);
}

function pine(ctx, x, y, size, look, snow = false) {
  box(ctx, x - 2, y - 2, 0, 4, 4, size * 0.53, ["#BF8F72", "#976C61", "#755858"]);
  for (let i = 0; i < 3; i++) {
    const level = size * (0.44 + i * 0.26);
    const canopySize = size * (0.52 - i * 0.11);
    const canopy = [look.edge, look.plant, look.shadow];
    mound(ctx, x, y, level, canopySize, size * 0.64, canopy);
    if (snow) {
      mound(ctx, x, y, level + size * 0.29, canopySize * 0.55, size * 0.40,
            [look.surface, look.surface, look.edge]);
    }
  }
}

function gardenTree(ctx, x, y, size, look, flowering) {
  box(ctx, x - 2, y - 2, 0, 4, 4, size, ["#BA9979", "#976F64", "#755A59"]);
  const color = flowering ? look.accent : look.plant;
  const edge = flowering ? look.accent : look.edge;
  box(ctx, x - size * 0.42, y - size * 0.42, size * 0.66, size * 0.84, size * 0.84,
      size * 0.48, [color, edge, look.shadow]);
  box(ctx, x - size * 0.30, y - size * 0.30, size * 1.14, size * 0.60, size * 0.60,
      size * 0.24, [look.surface, color, edge]);
}

function cabin(ctx, x, y, look, time, snowy = false, size = 1) {
  const w = 37 * size;
  const d = 30 * size;
  const h = 27 * size;
  const peak = h + 16 * size;
  const walls = look.dark ? ["#9C9090", "#8D746F", "#665F71"] : ["#FAEED9", "#E3C5A7", "#C8A69C"];
  box(ctx, x, y, 0, w, d, h, walls);
  const leftRoof = snowy ? look.surface : look.plant;
  const rightRoof = snowy ? look.edge : look.shadow;
  face(ctx, [[x, y + d, h], [x + w, y + d, h], [x + w / 2, y + d, peak]], walls[1]);
  face(ctx, [[x - 4, y - 3, h], [x - 4, y + d + 3, h],
             [x + w / 2, y + d + 3, peak], [x + w / 2, y - 3, peak]], leftRoof);
  face(ctx, [[x + w / 2, y - 3, peak], [x + w / 2, y + d + 3, peak],
             [x + w + 4, y + d + 3, h], [x + w + 4, y - 3, h]], rightRoof);
  beam(ctx, [x + w / 2, y - 3, peak], [x + w / 2, y + d + 3, peak], look.surface, 1.2);

  const windowY = y + d + 0.09;
  const windowX = x + w * 0.66;
  const [screenX, screenY] = project(windowX, windowY, h * 0.46);
  const light = 0.75 + Math.sin(time * 1.1 + x * 0.04) * 0.20;
  if (look.dark) shadow(ctx, screenX, screenY, 13 * size, 9 * size, "#FFD68A", light * 0.22);
  face(ctx, [[x + w * 0.15, windowY, 0], [x + w * 0.39, windowY, 0],
             [x + w * 0.39, windowY, h * 0.53], [x + w * 0.15, windowY, h * 0.53]], rightRoof);
  ctx.save();
  ctx.globalAlpha *= light;
  face(ctx, [[windowX - 5 * size, windowY, h * 0.30], [windowX + 5 * size, windowY, h * 0.30],
             [windowX + 5 * size, windowY, h * 0.63], [windowX - 5 * size, windowY, h * 0.63]],
       look.dark ? "#FFD888" : "#AFC7CE");
  ctx.restore();
  beam(ctx, [windowX, windowY, h * 0.30], [windowX, windowY, h * 0.63], walls[2], 0.8);
}

function lamp(ctx, x, y, look, time, size = 1) {
  const z = 23 * size;
  const s = 6 * size;
  const height = 9 * size;
  const glow = 0.67 + 0.24 * Math.sin(time * 1.20 + x * 0.048 + y * 0.025);
  box(ctx, x - 3 * size, y - 3 * size, 0, 6 * size, 6 * size, 2 * size,
      [look.accent, look.edge, look.shadow]);
  beam(ctx, [x, y, 0], [x, y, z + height + 1], look.plant, 1.4 * size);
  if (look.dark) {
    const [px, py] = project(x, y, z + height * 0.55);
    shadow(ctx, px, py, 11 * size, 9 * size, look.accent, 0.25 * glow);
  }
  ctx.save();
  ctx.globalAlpha *= glow;
  box(ctx, x - s / 2, y - s / 2, z, s, s, height,
      ["#FBE2A9", look.accent, "#C78461"]);
  ctx.restore();
}

function waveMarks(ctx, look, time, count = 8) {
  for (let i = 0; i < count; i++) {
    const x = -49 + (i * 39) % 96;
    const y = -55 + (i * 31) % 108;
    const offset = Math.sin(time * 1.10 + i) * 6;
    ctx.save();
    ctx.globalAlpha *= 0.37 + (i % 3) * 0.06;
    beam(ctx, [x + offset, y, 0.4], [x + offset + 9 + (i % 4) * 3, y, 0.4], look.paper, 1.8);
    ctx.restore();
  }
}

function bridgeArch(ctx, y, look, front) {
  const outer = [[-42, y, 0], [-42, y, 16], [-29, y, 29], [-14, y, 38], [14, y, 38],
                 [29, y, 29], [42, y, 16], [42, y, 0]];
  const opening = [[30, y, 0], [27, y, 10], [19, y, 20], [9, y, 25], [-9, y, 25],
                   [-19, y, 20], [-27, y, 10], [-30, y, 0]];
  face(ctx, outer.concat(opening), front ? look.accent : look.shadow);
  return outer;
}

function boat(ctx, x, y, look, time) {
  face(ctx, [[x - 6, y - 17, 5], [x + 6, y - 17, 5], [x + 8, y - 11, 1],
             [x + 7, y + 16, 2], [x, y + 23, 6], [x - 7, y + 16, 2]], look.shadow);
  face(ctx, [[x, y - 23, 7], [x + 7, y - 14, 7], [x + 7, y + 14, 7],
             [x, y + 22, 8], [x - 7, y + 14, 7], [x - 7, y - 14, 7]], look.plant);
  beam(ctx, [x, y + 17, 6], [x, y + 17, 13], look.accent, 1.5);
  box(ctx, x - 2, y + 15, 13, 4, 5, 4, [look.accent, "#E9AE66", look.plant]);
  for (let i = 0; i < 3; i++) {
    const row = y - 9 + i * 8;
    const oar = 4 * Math.sin(time * 3.1 + i * 0.65);
    beam(ctx, [x - 2, row, 9], [x - 12, row - oar, 1], look.paper, 1.5);
    beam(ctx, [x + 2, row, 9], [x + 12, row - oar, 1], look.paper, 1.5);
  }
}

function riverScene({ ctx, look, time }) {
  modelBase(ctx, look, look.dark ? "#3B6175" : "#86CBDB");
  waveMarks(ctx, look, time, 10);
  bridgeArch(ctx, -8, look, false);
  const passage = (0.22 + time / 11) % 1;
  const y = -53 + passage * 106;
  const paintBoat = () => {
    ctx.save();
    ctx.globalAlpha *= Math.min(1, passage * 14, (1 - passage) * 14);
    boat(ctx, Math.sin(time * 0.70) * 3, y, look, time);
    ctx.restore();
  };
  if (y < 8) paintBoat();
  const front = bridgeArch(ctx, 8, look, true);
  for (let i = 1; i < front.length - 2; i++) {
    const [x1, , z1] = front[i];
    const [x2, , z2] = front[i + 1];
    face(ctx, [[x1, -8, z1], [x2, -8, z2], [x2, 8, z2], [x1, 8, z1]], look.surface);
    beam(ctx, [x1, 8, z1 - 3], [x2, 8, z2 - 3], look.edge, 1);
  }
  if (y >= 8) paintBoat();
}

function seasonalParticles(ctx, look, time, count, kind) {
  ctx.save();
  if (kind === "snow") ctx.fillStyle = look.dark ? "#DCE6F3" : "#FFFFFF";
  else ctx.fillStyle = look.accent;
  for (let i = 0; i < count; i++) {
    const phase = (i * 0.618 + time * (0.061 + (i % 5) * 0.013)) % 1;
    const x = -93 + (i * 47) % 190 + Math.sin(time * 0.68 + i) * 9;
    const y = -120 + phase * 158;
    const size = 1 + (i % 4) * 0.45;
    ctx.globalAlpha = Math.sin(phase * Math.PI) * (kind === "snow" ? 0.88 : 0.75);
    ctx.beginPath();
    ctx.ellipse(x, y, size, kind === "snow" ? size : size * 0.53, time * 0.62 + i, 0, turn);
    ctx.fill();
  }
  ctx.restore();
}

function winterVillage(snowCount) {
  return ({ ctx, look, time }) => {
    modelBase(ctx, look);
    pine(ctx, 44, -34, 25, look, true);
    pine(ctx, 57, -14, 17, look, true);
    cabin(ctx, -31, -31, look, time, true);
    box(ctx, -22, 4, 0, 11, 53, 0.8, [look.edge, look.edge, look.shadow]);
    pine(ctx, -52, 13, 21, look, true);
    lamp(ctx, -16, 40, look, time, 0.68);
    pine(ctx, 41, 46, 15, look, true);
    seasonalParticles(ctx, look, time, snowCount, "snow");
  };
}

function park(mode, count) {
  return ({ ctx, look, time }) => {
    modelBase(ctx, look);
    box(ctx, -11, -59, 0, 23, 118, 0.7, [look.dark ? "#6F6868" : "#EFDFBE", look.edge, look.shadow]);
    for (let i = 0; i < count; i++) {
      const y = -44 + i * 17;
      const x = i % 2 ? 33 + (i % 3) * 10 : -37 - (i % 3) * 6;
      gardenTree(ctx, x, y, 15 + (i * 7) % 13, look, mode === "blossom");
    }
    lamp(ctx, -7, 47, look, time, 0.63);
    if (mode === "blossom" || mode === "leaves") seasonalParticles(ctx, look, time, 14, mode);
  };
}

function allotment(rows) {
  return ({ ctx, look, time }) => {
    modelBase(ctx, look);
    for (let row = 0; row < rows; row++) {
      const x = -60 + row * 21;
      box(ctx, x, -41, 0, 14, 78, 2, [look.edge, look.shadow, look.shadow]);
      for (let plant = 0; plant < 6; plant++) {
        const y = -33 + plant * 13;
        const height = 7 + ((row + plant) * 7) % 10;
        const sway = Math.sin(time * 1.18 + row * 0.34 + plant * 0.55) * 2;
        beam(ctx, [x + 7, y, 2], [x + 7 + sway, y, height], look.plant, 1.7);
        box(ctx, x + 5 + sway, y - 2, height - 3, 4, 4, 5,
            [look.surface, look.accent, look.edge]);
      }
    }
    lamp(ctx, 55, 46, look, time, 0.58);
  };
}

function plaza(lights, cottage) {
  return ({ ctx, look, time }) => {
    modelBase(ctx, look);
    box(ctx, -47, -50, 0, 94, 96, 2, [look.dark ? "#6D6066" : "#F4E0CC", look.edge, look.shadow]);
    if (cottage) cabin(ctx, -32, -38, look, time);
    for (let i = 0; i < lights; i++) {
      const x = i % 2 ? -37 : 40;
      const y = -37 + Math.floor(i / 2) * 29;
      lamp(ctx, x, y, look, time, i % 3 === 0 ? 1 : 0.82);
    }
    box(ctx, -12, 34, 2, 24, 11, 4, [look.plant, look.edge, look.shadow]);
  };
}

function pond({ ctx, look, time }) {
  modelBase(ctx, look, look.dark ? "#3D6270" : "#A3D8D9");
  waveMarks(ctx, look, time);
  for (let i = 0; i < 7; i++) {
    const x = -56 + (i * 43) % 109;
    const y = -41 + (i * 31) % 90;
    const [px, py] = project(x, y, 1.5 + Math.sin(time + i) * 1.5);
    ctx.fillStyle = look.plant;
    ctx.beginPath();
    ctx.ellipse(px, py, 8 + i % 3, 4.2, 0, 0.45, turn - 0.45);
    ctx.lineTo(px, py);
    ctx.fill();
    if (i % 2 === 0) {
      mound(ctx, x - 2, y, 2.5, 3.6, 5, [look.surface, look.accent, look.edge]);
    }
  }
}

function cellModel({ ctx, width, height, time, finished }, look, prop) {
  ctx.fillStyle = look.paper;
  ctx.fillRect(0, 0, width, height);
  const edge = Math.min(width, height);
  ctx.translate(width - edge * 0.255, height - edge * 0.115);
  ctx.scale(edge / 195, edge / 195);
  shadow(ctx, 0, 6, 25, 10, look.shadow, 0.25);
  box(ctx, -19, -19, -4, 38, 38, 4, [look.surface, look.edge, look.shadow]);
  switch (prop) {
    case "cabin": cabin(ctx, -14, -13, look, time, true, 0.76); break;
    case "boat": boat(ctx, 0, -2, look, time); break;
    case "lamp": lamp(ctx, 0, 0, look, time, 0.98); break;
    case "pond":
      mound(ctx, 0, 0, 1, 11, 9, [look.surface, look.accent, look.edge]);
      return finished;
    default:
      gardenTree(ctx, 0, 0, 20, look, prop === "flower");
      return finished;
  }
}

function monthModel({ ctx, width, height, time }, look, scene) {
  const scale = Math.min(width, height) / 320;
  const w = width / scale;
  const h = height / scale;
  ctx.scale(scale, scale);
  ctx.fillStyle = look.paper;
  ctx.fillRect(0, 0, w, h);

  const deskLight = ctx.createRadialGradient(w * 0.67, h * 0.68, 22, w * 0.67, h * 0.68, 197);
  deskLight.addColorStop(0, look.edge + (look.dark ? "24" : "39"));
  deskLight.addColorStop(1, look.edge + "00");
  ctx.fillStyle = deskLight;
  ctx.fillRect(0, 0, w, h);

  ctx.save();
  ctx.translate(w * 0.665, h * 0.69);
  ctx.scale(0.94, 0.94);
  scene({ ctx, look, time });
  ctx.restore();

  // 模型上方仍会显示日期，减轻靠近文字中心的阴影。
  const veil = ctx.createLinearGradient(0, 0, w, 0);
  veil.addColorStop(0.30, look.paper + "57");
  veil.addColorStop(0.48, look.paper + "62");
  veil.addColorStop(0.78, look.paper + (look.dark ? "60" : "39"));
  veil.addColorStop(1, look.paper + "23");
  ctx.fillStyle = veil;
  ctx.fillRect(0, 0, w, h);
}

function theme({ appearance }) {
  const dark = appearance === "dark";
  function style(palette, icon, prop, scene) {
    const [paper, ink, surface, edge, shadowColor, accent, plant] = palette[appearance];
    const look = { paper, surface, edge, shadow: shadowColor, accent, plant, dark };
    return {
      cell: {
        subtitleColor: dark ? undefined : ink,
        background: (frame) => {
          if (frame.width >= 240 && frame.height >= 180) {
            monthModel(frame, look, scene);
            return;
          }
          return cellModel(frame, look, prop);
        }
      },
      badge: { color: ink, icon }
    };
  }

  const { spring, summer, autumn, winter, festival } = palettes;
  return {
    version: 1,
    festivals: {
      newYearsDay:        style(winter, "sparkles", "cabin", winterVillage(10)),
      springFestival:     style(festival, "sparkles", "lamp", plaza(7, true)),
      springFestivalEve:  style(festival, "flame.fill", "lamp", plaza(4, true)),
      lanternFestival:    style(festival, "sparkles", "lamp", plaza(8, false)),
      qingming:          style(spring, "cloud.rain", "tree", park("green", 6)),
      laborDay:          style(autumn, "leaf.fill", "tree", allotment(6)),
      dragonBoatFestival: style(summer, "leaf.fill", "boat", riverScene),
      midAutumnFestival:  style(autumn, "moon.stars.fill", "lamp", plaza(4, true)),
      nationalDay:       style(festival, "flag.fill", "lamp", plaza(6, false))
    },
    solarTerms: {
      startOfSpring:       style(spring, "leaf", "flower", park("blossom", 4)),
      rainWater:           style(spring, "drop", "pond", pond),
      awakeningOfInsects: style(spring, "bolt.fill", "tree", park("green", 7)),
      springEquinox:      style(spring, "sun.max", "flower", park("blossom", 6)),
      qingming:           style(spring, "cloud.rain", "tree", park("green", 6)),
      grainRain:          style(spring, "cloud.rain", "tree", allotment(4)),
      startOfSummer:      style(summer, "sun.max", "tree", park("green", 6)),
      grainFull:          style(summer, "leaf", "tree", allotment(4)),
      grainInEar:         style(autumn, "leaf.fill", "tree", allotment(6)),
      summerSolstice:     style(summer, "sun.max", "pond", pond),
      minorHeat:          style(summer, "sun.max", "pond", pond),
      majorHeat:          style(summer, "flame.fill", "lamp", plaza(3, false)),
      startOfAutumn:      style(autumn, "leaf", "tree", park("leaves", 5)),
      endOfHeat:          style(autumn, "wind", "pond", pond),
      whiteDew:           style(autumn, "drop", "tree", park("green", 6)),
      autumnEquinox:      style(autumn, "leaf.fill", "tree", park("leaves", 7)),
      coldDew:            style(autumn, "drop", "tree", park("leaves", 6)),
      frostDescent:       style(autumn, "sparkles", "tree", park("leaves", 7)),
      startOfWinter:      style(winter, "wind", "cabin", winterVillage(6)),
      xiaoxue:            style(winter, "snowflake", "cabin", winterVillage(15)),
      majorSnow:          style(winter, "snowflake", "cabin", winterVillage(33)),
      winterSolstice:     style(winter, "sun.max", "cabin", winterVillage(12)),
      minorCold:          style(winter, "snowflake", "cabin", winterVillage(19)),
      majorCold:          style(winter, "wind", "cabin", winterVillage(27))
    },
    schedules: [
      // 在此插入日程规则
    ]
  };
}
