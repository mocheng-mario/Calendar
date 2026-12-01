// Calendar 内置主题 · 二十四节气和九个节日

// 每行依次为底色、边缘色、文字色、主景色和高光色。
const palettes = {
  blossom: [
    ["#FFFDF9", "#F6E9EB", "#85465B", "#BC7288", "#DCA98B"],
    ["#29252E", "#3B2B38", "#F1B9C9", "#B97191", "#F7BDAB"]
  ],
  jade: [
    ["#FCFEF8", "#E3EFE6", "#326252", "#568575", "#A49358"],
    ["#242B2B", "#29403A", "#B4DFC7", "#588E7D", "#C7C891"]
  ],
  rain: [
    ["#F9FCFD", "#E0EBED", "#3B6172", "#5E8996", "#91B4AF"],
    ["#242933", "#2C3C47", "#B4D8E5", "#618F9F", "#95C8C4"]
  ],
  lotus: [
    ["#F7FDFB", "#E1F0E8", "#365F55", "#4E8D7B", "#CC8297"],
    ["#242B2D", "#2B3D3A", "#B7E1D1", "#5A9A86", "#E5A1B6"]
  ],
  sun: [
    ["#FFFCF5", "#F9ECD6", "#815025", "#C4854E", "#E4AE55"],
    ["#2E292A", "#43352D", "#F3D09D", "#B67C54", "#F0BC6E"]
  ],
  maple: [
    ["#FFFCF6", "#F6E8DC", "#854D36", "#B76A4F", "#D6A452"],
    ["#2E282A", "#40302D", "#F3C3A6", "#B67559", "#E5B375"]
  ],
  frost: [
    ["#FBFDFF", "#E4EDF6", "#416284", "#678BAB", "#A8BDDA"],
    ["#252B36", "#2D3E51", "#C6DDF4", "#6688AB", "#B1D4F3"]
  ],
  cinnabar: [
    ["#FFFBF8", "#F9E6DF", "#8F3536", "#AF4947", "#D69A54"],
    ["#2C252D", "#42292D", "#FFC4B2", "#BF6661", "#F4CA8A"]
  ],
  night: [
    ["#FCFBFF", "#EAE7F5", "#5D4E82", "#8174AC", "#CDA366"],
    ["#282735", "#36334B", "#DFD1F6", "#8174AA", "#F2D292"]
  ]
};

const turn = Math.PI * 2;

function sample(index, salt) {
  const value = Math.sin((index + 1) * 127.1 + salt * 311.7) * 43758.5453;
  return value - Math.floor(value);
}

function disc(ctx, x, y, radius) {
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, turn);
  ctx.fill();
}

function ellipse(ctx, x, y, rx, ry, angle = 0) {
  ctx.beginPath();
  ctx.ellipse(x, y, rx, ry, angle, 0, turn);
  ctx.fill();
}

function halo(ctx, x, y, radius, color) {
  const glow = ctx.createRadialGradient(x, y, 0, x, y, radius);
  glow.addColorStop(0, color);
  glow.addColorStop(1, color + "00");
  ctx.fillStyle = glow;
  disc(ctx, x, y, radius);
}

// 绘制可随窗口宽度延展的远山，雾层随时间轻微移动。
function hills(level = 0.76, relief = 56, direction = 1) {
  return ({ ctx, w, h, time, color }) => {
    if (direction < 0) {
      ctx.translate(w, 0);
      ctx.scale(-1, 1);
    }
    const y = h * level;
    const fog = Math.sin(time * 0.19) * 7;
    for (let layer = 0; layer < 2; layer++) {
      const low = y + layer * 33;
      const high = relief * (1 - layer * 0.25);
      const wash = ctx.createLinearGradient(0, low - high, 0, h);
      wash.addColorStop(0, color);
      wash.addColorStop(1, color + "00");
      ctx.fillStyle = wash;
      ctx.globalAlpha = 0.30 + layer * 0.12;
      ctx.beginPath();
      ctx.moveTo(0, low - high * 0.32);
      ctx.bezierCurveTo(w * 0.10, low - high * 1.38, w * 0.21, low - high, w * 0.32, low - high * 0.28);
      ctx.bezierCurveTo(w * 0.48, low + 20, w * 0.56, low - high * 0.78 + fog, w * 0.68, low - high * 0.46 + fog);
      ctx.bezierCurveTo(w * 0.83, low - high * 0.22, w * 0.94, low + 19, w, low - 10);
      ctx.lineTo(w, h);
      ctx.lineTo(0, h);
      ctx.closePath();
      ctx.fill();
    }
  };
}

function sun(xRatio, yRatio, radius) {
  return ({ ctx, w, h, time, color, light }) => {
    const x = w * xRatio;
    const y = h * yRatio + Math.sin(time * 0.21) * 3;
    ctx.globalAlpha = 0.43;
    halo(ctx, x, y, radius * 2.5, light);

    const disk = ctx.createLinearGradient(x, y - radius, x, y + radius);
    disk.addColorStop(0, light);
    disk.addColorStop(1, color + "24");
    ctx.fillStyle = disk;
    ctx.globalAlpha = 0.71;
    disc(ctx, x, y, radius);
  };
}

function waterways(level, bands = 4) {
  return ({ ctx, w, h, time, color, light }) => {
    ctx.lineWidth = 1;
    for (let i = 0; i < bands; i++) {
      const y = h * level + i * 11;
      const shift = Math.sin(time * 0.62 + i * 0.8) * 7;
      const pigment = i % 2 ? light : color;
      const glint = ctx.createLinearGradient(0, 0, w, 0);
      glint.addColorStop(0, pigment + "00");
      glint.addColorStop(0.22, pigment);
      glint.addColorStop(0.78, pigment);
      glint.addColorStop(1, pigment + "00");
      ctx.strokeStyle = glint;
      ctx.globalAlpha = 0.27 - i * 0.025;
      ctx.beginPath();
      ctx.moveTo(0, y + 15);
      ctx.bezierCurveTo(w * 0.30, y - 27 + shift, w * 0.57, y + 23, w, y - 10 - shift);
      ctx.stroke();
    }
  };
}

function rainfall(count, slant, speed) {
  return ({ ctx, w, h, time, color }) => {
    ctx.strokeStyle = color;
    ctx.lineCap = "round";
    for (let i = 0; i < count; i++) {
      const phase = (sample(i, 1) + time * speed * (0.75 + sample(i, 2) * 0.5)) % 1;
      const x = (sample(i, 3) * 1.08 - 0.04) * w + slant * phase;
      const y = phase * (h + 28) - 14;
      const length = 9 + sample(i, 4) * 16;
      ctx.globalAlpha = Math.sin(phase * Math.PI) * (0.19 + sample(i, 5) * 0.25);
      ctx.lineWidth = 0.65 + sample(i, 5) * 0.65;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + slant * length / h, y + length);
      ctx.stroke();
    }
    ctx.lineWidth = 0.9;
    for (let i = 0; i < 5; i++) {
      const phase = (time * 0.3 + sample(i, 7)) % 1;
      const x = (0.10 + sample(i, 8) * 0.80) * w;
      const y = (0.76 + sample(i, 9) * 0.20) * h;
      ctx.globalAlpha = (1 - phase) * 0.36;
      ctx.beginPath();
      ctx.ellipse(x, y, 2 + phase * 23, 1 + phase * 5.5, 0, 0, turn);
      ctx.stroke();
    }
  };
}

function flower(ctx, x, y, size, color, center) {
  ctx.fillStyle = color;
  for (let i = 0; i < 5; i++) {
    const angle = i * turn / 5;
    ellipse(ctx, x + Math.cos(angle) * size * 0.55, y + Math.sin(angle) * size * 0.55,
      size * 0.63, size * 0.42, angle);
  }
  ctx.fillStyle = center;
  disc(ctx, x, y, size * 0.26);
}

function springBranch(bloom) {
  return ({ ctx, w, h, time, color, light, ink }) => {
    ctx.translate(w, h * 0.10);
    ctx.rotate(Math.sin(time * 0.55) * 0.045);
    ctx.strokeStyle = ink;
    ctx.lineCap = "round";
    ctx.globalAlpha = 0.52;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(10, 2);
    ctx.quadraticCurveTo(-52, 2, -120, 53);
    ctx.moveTo(-39, 15);
    ctx.quadraticCurveTo(-78, 20, -94, 8);
    ctx.moveTo(-78, 29);
    ctx.quadraticCurveTo(-88, 47, -97, 60);
    ctx.stroke();
    ctx.globalAlpha = 0.72;
    for (const [x, y, size] of [[-116, 50, 6], [-92, 9, 5], [-96, 59, 7], [-69, 26, 5], [-46, 18, 8]]) {
      if (bloom) {
        flower(ctx, x, y, size, color, light);
      } else {
        ctx.fillStyle = color;
        ellipse(ctx, x, y, size * 1.25, size * 0.46, -0.63);
      }
    }
  };
}

function willow({ ctx, w, h, time, color }) {
  ctx.translate(w * 0.02, h * 0.12);
  ctx.lineCap = "round";
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  for (let i = 0; i < 5; i++) {
    const x = 12 + i * 12;
    const length = 85 - i * 11;
    const sway = Math.sin(time * 0.77 + i * 0.6) * 5;
    ctx.globalAlpha = 0.49 - i * 0.05;
    ctx.lineWidth = 1.25;
    ctx.beginPath();
    ctx.moveTo(-10, -27);
    ctx.bezierCurveTo(x * 1.05, -25, x * 1.18, length * 0.55, x + sway, length);
    ctx.stroke();
    for (let j = 0; j < 3; j++) {
      const left = j % 2 === 0;
      ellipse(ctx, x + (left ? -4 : 6) + sway * j / 3, length * (0.37 + j * 0.26),
        5.5, 1.4, left ? 0.98 : -0.9);
    }
  }
}

function petals({ ctx, w, h, time, color, light }) {
  for (let i = 0; i < 10; i++) {
    const phase = (time * (0.076 + sample(i, 1) * 0.042) + sample(i, 4)) % 1;
    const x = w * (0.18 + sample(i, 6) * 0.78) - phase * 56;
    const y = phase * (h + 20) - 10;
    ctx.globalAlpha = Math.sin(phase * Math.PI) * 0.5;
    ctx.fillStyle = i % 3 ? color : light;
    ellipse(ctx, x + Math.sin(phase * turn + i) * 9, y, 4.5, 1.9, phase * turn + i);
  }
}

function fireflies({ ctx, w, h, time, light }) {
  for (let i = 0; i < 9; i++) {
    const phase = time * 0.86 + sample(i, 6) * turn;
    const x = w * (0.12 + sample(i, 3) * 0.8) + Math.sin(phase) * 12;
    const y = h * (0.40 + sample(i, 4) * 0.51) + Math.cos(phase * 0.8) * 7;
    const shine = 0.5 + Math.sin(phase + i) * 0.5;
    ctx.globalAlpha = 0.31 * shine;
    halo(ctx, x, y, 8, light);
    ctx.fillStyle = light;
    ctx.globalAlpha = 0.20 + 0.59 * shine;
    disc(ctx, x, y, 1.1 + shine * 0.8);
  }
}

function springThunder({ ctx, w, h, time, light }) {
  const x = w * 0.79;
  const y = h * 0.28;
  const flash = Math.max(0, 1 - Math.abs(time % 8 - 1.1) * 2.4);
  ctx.globalAlpha = 0.26 + flash * 0.46;
  halo(ctx, x, y, 77, light);
  ctx.strokeStyle = light;
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(x + 20, y - 17);
  ctx.lineTo(x + 1, y - 2);
  ctx.lineTo(x + 10, y + 2);
  ctx.lineTo(x - 10, y + 19);
  ctx.stroke();
}

function stems(kind, count, tall) {
  return ({ ctx, w, h, time, color, light }) => {
    ctx.lineCap = "round";
    for (let i = 0; i < count; i++) {
      const x = i % 2 ? w - sample(i, 2) * 86 : sample(i, 2) * 86;
      const height = tall * (0.48 + sample(i, 3) * 0.63);
      const lean = (sample(i, 5) - 0.5) * 0.46 + Math.sin(time * 0.83 + i * 0.41) * 0.09;
      ctx.save();
      ctx.translate(x, h + 7);
      ctx.rotate(lean);
      ctx.globalAlpha = 0.36 + sample(i, 6) * 0.35;
      ctx.strokeStyle = color;
      ctx.lineWidth = 1.25;
      ctx.beginPath();
      ctx.moveTo(0, 0);
      ctx.quadraticCurveTo(0, -height * 0.58, 4, -height);
      ctx.stroke();

      ctx.fillStyle = kind === "grain" ? light : color;
      const pairs = kind === "grain" ? 5 : 2;
      for (let j = 0; j < pairs; j++) {
        const y = -height + j * (kind === "grain" ? 4.8 : height * 0.22);
        const size = kind === "grain" ? 4.8 - (pairs - 1 - j) * 0.42 : 6.5;
        ellipse(ctx, 0.5, y, size, size * 0.34, 0.76);
        ellipse(ctx, 7, y - 1.5, size, size * 0.34, -0.76);
      }
      ctx.restore();
    }
  };
}

function dew(cold) {
  return ({ ctx, w, h, time, color, light }) => {
    for (let i = 0; i < 5; i++) {
      const x = w * (0.07 + i * 0.21);
      const y = h * (0.80 + sample(i, 1) * 0.12);
      const r = 3 + sample(i, 2) * (cold ? 5 : 3);
      ctx.globalAlpha = 0.47;
      ctx.strokeStyle = color;
      ctx.lineWidth = 0.8;
      ctx.beginPath();
      ctx.moveTo(x - 22, y + 11);
      ctx.quadraticCurveTo(x - 4, y - 8, x + 21, y + 3);
      ctx.stroke();

      ctx.fillStyle = color;
      disc(ctx, x, y - r, r);
      ctx.fillStyle = light;
      ctx.globalAlpha = 0.48 + Math.sin(time * 0.75 + i) * 0.25;
      disc(ctx, x - r * 0.32, y - r * 1.29, r * 0.28);
    }
  };
}

function lotus({ ctx, w, h, time, color, light }) {
  for (const [px, py, radius, bloom] of [[0.16, 0.91, 27, false], [0.81, 0.80, 23, true], [0.92, 0.91, 30, false]]) {
    const x = w * px + Math.sin(time * 0.57 + px * 8) * 5;
    const y = h * py;
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(1, 0.35);
    ctx.globalAlpha = 0.52;
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.arc(0, 0, radius, -0.28, turn - 0.70);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
    if (bloom) {
      ctx.globalAlpha = 0.75;
      flower(ctx, x, y - 7, 8, light, color);
    }
  }
}

function mapleLeaves(count, wind) {
  return ({ ctx, w, h, time, color, light }) => {
    for (let i = 0; i < count; i++) {
      const phase = (sample(i, 2) + time * (0.055 + sample(i, 3) * 0.045)) % 1;
      const x = (sample(i, 4) * 1.18 - 0.09) * w + wind * (phase - 0.5) + Math.sin(phase * turn + i) * 14;
      const size = 0.42 + sample(i, 5) * 0.65;
      ctx.save();
      ctx.translate(x, phase * (h + 34) - 17);
      ctx.rotate(phase * turn + i);
      ctx.scale(size, size);
      ctx.globalAlpha = Math.sin(phase * Math.PI) * 0.65;
      ctx.fillStyle = i % 3 ? color : light;
      ctx.beginPath();
      ctx.moveTo(0, -12);
      ctx.lineTo(3, -4);
      ctx.lineTo(8, -7);
      ctx.lineTo(7, -2);
      ctx.lineTo(12, 0);
      ctx.lineTo(3, 6);
      ctx.lineTo(0, 5);
      ctx.lineTo(-3, 6);
      ctx.lineTo(-12, 0);
      ctx.lineTo(-7, -2);
      ctx.lineTo(-8, -7);
      ctx.lineTo(-3, -4);
      ctx.closePath();
      ctx.fill();
      ctx.strokeStyle = ctx.fillStyle;
      ctx.beginPath();
      ctx.moveTo(0, 5);
      ctx.lineTo(0, 10);
      ctx.stroke();
      ctx.restore();
    }
  };
}

function iceCrystal(ctx, x, y, radius, rotation) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rotation);
  ctx.beginPath();
  for (let i = 0; i < 6; i++) {
    ctx.moveTo(0, 0);
    ctx.lineTo(0, -radius);
    ctx.moveTo(-radius * 0.22, -radius * 0.75);
    ctx.lineTo(0, -radius * 0.51);
    ctx.lineTo(radius * 0.22, -radius * 0.75);
    ctx.rotate(turn / 6);
  }
  ctx.stroke();
  ctx.restore();
}

function frostCrystals(count) {
  return ({ ctx, w, h, time, color }) => {
    ctx.strokeStyle = color;
    ctx.lineWidth = 0.9;
    ctx.lineCap = "round";
    for (let i = 0; i < count; i++) {
      const radius = 7 + sample(i, 5) * 17;
      const x = w * (i + 0.5) / count;
      const y = h - sample(i, 3) * 43;
      ctx.globalAlpha = 0.42 + Math.sin(time * 0.64 + i) * 0.14;
      iceCrystal(ctx, x, y, radius, sample(i, 6) * turn);
    }
  };
}

function snowfall(count, wind, speed) {
  return ({ ctx, w, h, time, color, light }) => {
    ctx.strokeStyle = light;
    ctx.lineWidth = 0.8;
    for (let i = 0; i < count; i++) {
      const phase = (sample(i, 3) + time * speed * (0.6 + sample(i, 1) * 0.7)) % 1;
      const x = (sample(i, 5) * 1.16 - 0.08) * w + wind * (phase - 0.5) + Math.sin(phase * turn + i) * 7;
      const y = phase * (h + 26) - 13;
      ctx.globalAlpha = Math.sin(phase * Math.PI) * (0.30 + sample(i, 2) * 0.36);
      if (i % 9 === 0) {
        iceCrystal(ctx, x, y, 5 + sample(i, 4) * 6, phase * turn * 0.3 + i);
      } else {
        ctx.fillStyle = i % 2 ? color : light;
        disc(ctx, x, y, 0.8 + sample(i, 4) * 1.7);
      }
    }
  };
}

function fireworks(bursts, rays, tempo) {
  return ({ ctx, w, h, time, color, light }) => {
    const centers = [[0.76, 0.27, 59], [0.20, 0.42, 44], [0.84, 0.67, 39]];
    ctx.lineCap = "round";
    for (let i = 0; i < bursts; i++) {
      const [px, py, spread] = centers[i];
      const phase = (time * tempo + 0.34 + i * 0.41) % 1;
      const bloom = 1 - Math.pow(1 - phase, 2.5);
      const opacity = Math.sin(phase * Math.PI);
      const x = w * px;
      const y = h * py;
      ctx.globalAlpha = opacity * 0.36;
      halo(ctx, x, y, spread, light);
      if (phase < 0.17) {
        ctx.strokeStyle = light;
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.moveTo(x - (0.17 - phase) * 61, y + (0.17 - phase) * 275);
        ctx.lineTo(x - (0.17 - phase) * 4, y + (0.17 - phase) * 180);
        ctx.stroke();
      }
      for (let j = 0; j < rays; j++) {
        const angle = j * turn / rays + i;
        const radius = (0.48 + sample(j, i + 7) * 0.62) * spread;
        const gravity = phase * phase * (9 + sample(j, 8) * 19);
        const dx = Math.cos(angle) * radius * bloom;
        const dy = Math.sin(angle) * radius * bloom;
        ctx.globalAlpha = opacity * 0.64;
        ctx.strokeStyle = j % 3 ? light : color;
        ctx.lineWidth = 0.65 + sample(j, 9) * 0.7;
        ctx.beginPath();
        ctx.moveTo(x + dx * 0.48, y + dy * 0.48 + gravity * 0.30);
        ctx.quadraticCurveTo(x + dx * 0.86, y + dy * 0.90 + gravity * 0.62, x + dx, y + dy + gravity);
        ctx.stroke();
      }
    }
  };
}

function drawLantern(ctx, x, y, size, angle, color, light, hanging) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  ctx.scale(size, size);

  ctx.globalAlpha = 0.36;
  halo(ctx, 0, 0, 48, light);
  ctx.globalAlpha = 0.68;
  ctx.lineWidth = 0.9;
  ctx.strokeStyle = color;
  ctx.beginPath();
  if (hanging) {
    ctx.moveTo(0, -120);
    ctx.lineTo(0, -22);
  }
  ctx.moveTo(0, 20);
  ctx.lineTo(0, 31);
  ctx.stroke();

  const silk = ctx.createLinearGradient(-21, -18, 16, 18);
  silk.addColorStop(0, color);
  silk.addColorStop(0.56, light);
  silk.addColorStop(1, color);
  ctx.fillStyle = silk;
  ctx.globalAlpha = 0.84;
  ellipse(ctx, 0, 0, 22, 19);
  ctx.strokeStyle = color;
  ctx.globalAlpha = 0.64;
  ctx.beginPath();
  ctx.moveTo(14, 0);
  ctx.ellipse(0, 0, 14, 19, 0, 0, turn);
  ctx.moveTo(6, 0);
  ctx.ellipse(0, 0, 6, 19, 0, 0, turn);
  ctx.stroke();

  ctx.fillStyle = color;
  ctx.fillRect(-9, -21, 18, 3);
  ctx.fillRect(-9, 18, 18, 3);
  ctx.fillStyle = light;
  ctx.fillRect(-4, 29, 8, 2);
  ctx.lineWidth = 0.65;
  ctx.beginPath();
  for (let i = -3; i <= 3; i += 2) {
    ctx.moveTo(i, 31);
    ctx.lineTo(i * 1.2, 41 - Math.abs(i));
  }
  ctx.stroke();
  ctx.restore();
}

function hangingLanterns({ ctx, w, h, time, color, light }) {
  drawLantern(ctx, w * 0.12, h * 0.28, 0.91, Math.sin(time * 0.8) * 0.085, color, light, true);
  drawLantern(ctx, w * 0.87, h * 0.23, 1.12, Math.sin(time * 0.76 + 1.4) * 0.09, color, light, true);
}

function rooftops({ ctx, w, h, color, light }) {
  ctx.fillStyle = color;
  ctx.strokeStyle = light;
  ctx.lineWidth = 1.15;
  for (const [ratio, level, size] of [[0.16, 0.89, 55], [0.75, 0.95, 70], [0.93, 0.89, 45]]) {
    const x = w * ratio;
    const y = h * level;
    ctx.globalAlpha = 0.30;
    ctx.beginPath();
    ctx.moveTo(x - size, y + 3);
    ctx.quadraticCurveTo(x - size * 0.26, y, x, y - 25);
    ctx.quadraticCurveTo(x + size * 0.31, y - 1, x + size, y + 3);
    ctx.quadraticCurveTo(x + size * 0.39, y + 10, x, y + 8);
    ctx.quadraticCurveTo(x - size * 0.40, y + 10, x - size, y + 3);
    ctx.fill();
    ctx.fillRect(x - size * 0.55, y + 6, size * 1.1, h - y);
    ctx.globalAlpha = 0.49;
    ctx.stroke();
    ctx.globalAlpha = 0.46;
    for (let i = -1; i <= 1; i++) {
      ctx.strokeRect(x + i * 17 - 2.5, y + 13, 5, 8);
    }
  }
}

function floatingLanterns({ ctx, w, h, time, color, light }) {
  for (let i = 0; i < 7; i++) {
    const phase = (sample(i, 6) + time * (0.037 + sample(i, 3) * 0.025)) % 1;
    const x = w * (0.14 + sample(i, 1) * 0.72) + Math.sin(phase * turn + i) * 9;
    const y = h * (0.78 - phase * 0.69);
    const size = (0.44 + sample(i, 4) * 0.52) * Math.sin(phase * Math.PI);
    if (size < 0.06) continue;
    drawLantern(ctx, x, y, size, Math.sin(time * 0.65 + i) * 0.11, color, light, false);
  }
}

function furrows({ ctx, w, h, time, color }) {
  const horizon = h * 0.70;
  ctx.lineWidth = 1.5;
  for (let i = 0; i < 8; i++) {
    const x = w * i / 7;
    const sheen = Math.sin(time * 0.65 + i * 0.42);
    ctx.strokeStyle = color;
    ctx.globalAlpha = 0.30 + sheen * 0.08;
    ctx.beginPath();
    ctx.moveTo(w * 0.65 + (x - w * 0.65) * 0.24, horizon + i * 1.4);
    ctx.quadraticCurveTo(w * 0.52 + (x - w * 0.52) * 0.62, h * 0.78, x, h + 5);
    ctx.stroke();
  }
}

function dragonBoat({ ctx, w, h, time, color, light, ink }) {
  ctx.translate(w * 0.72 + Math.sin(time * 0.53) * 20, h * 0.80 + Math.sin(time * 1.5) * 2);
  ctx.fillStyle = color;
  ctx.strokeStyle = light;
  ctx.lineWidth = 1.4;
  ctx.globalAlpha = 0.78;
  ctx.beginPath();
  ctx.moveTo(-64, -4);
  ctx.quadraticCurveTo(-45, 4, 45, -2);
  ctx.quadraticCurveTo(55, -6, 55, -18);
  ctx.quadraticCurveTo(55, -27, 64, -24);
  ctx.lineTo(70, -20);
  ctx.lineTo(62, -17);
  ctx.quadraticCurveTo(63, 9, 41, 13);
  ctx.quadraticCurveTo(-44, 19, -64, -4);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();
  ctx.fillStyle = ink;
  disc(ctx, 61, -21, 1.4);

  for (let i = 0; i < 6; i++) {
    const x = -43 + i * 15;
    ctx.save();
    ctx.translate(x, -2);
    ctx.rotate(Math.sin(time * 2.7 - i * 0.36) * 0.49 - 0.28);
    ctx.strokeStyle = ink;
    ctx.fillStyle = light;
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(0, -15);
    ctx.lineTo(0, 17);
    ctx.stroke();
    ellipse(ctx, 0, 16, 2.2, 6.6);
    ctx.restore();
  }

  ctx.strokeStyle = color;
  ctx.lineWidth = 1.2;
  for (let i = 0; i < 3; i++) {
    const phase = (time * 0.54 + i / 3) % 1;
    ctx.globalAlpha = (1 - phase) * 0.63;
    ctx.beginPath();
    ctx.moveTo(-51 - phase * 75, 17 + i * 4);
    ctx.quadraticCurveTo(-30 - phase * 24, 23 + i * 4, 40 - phase * 58, 17 + i * 4);
    ctx.stroke();
  }
}

function fullMoon({ ctx, w, h, time, color, light }) {
  const x = w * 0.77;
  const y = h * 0.34;
  const radius = 42;
  ctx.globalAlpha = 0.39 + Math.sin(time * 0.54) * 0.04;
  halo(ctx, x, y, 101, light);

  const disk = ctx.createLinearGradient(x - radius * 0.65, y - radius, x + radius, y + radius);
  disk.addColorStop(0, light);
  disk.addColorStop(1, light + "68");
  ctx.fillStyle = disk;
  ctx.globalAlpha = 0.88;
  disc(ctx, x, y, radius);

  ctx.fillStyle = color;
  for (const [dx, dy, rx, ry] of [[-13, -11, 13, 8], [-19, 8, 8, 12], [10, 12, 14, 8], [18, -16, 7, 5]]) {
    ctx.globalAlpha = 0.13;
    ellipse(ctx, x + dx, y + dy, rx, ry, -0.52);
  }
}

function ribbons({ ctx, w, h, time, color, light }) {
  for (let i = 0; i < 2; i++) {
    const y = h * (0.85 + i * 0.11);
    const sway = Math.sin(time * 0.70 + i) * 9;
    const silk = ctx.createLinearGradient(0, 0, w, 0);
    silk.addColorStop(0, color);
    silk.addColorStop(0.48, color + "20");
    silk.addColorStop(0.78, color + "70");
    silk.addColorStop(1, color);
    ctx.fillStyle = silk;
    ctx.globalAlpha = 0.65 - i * 0.19;
    ctx.beginPath();
    ctx.moveTo(0, y - 21);
    ctx.bezierCurveTo(w * 0.32, y + 24 + sway, w * 0.67, y - 108, w, y - 63 - sway);
    ctx.lineTo(w, y - 28 - sway);
    ctx.bezierCurveTo(w * 0.64, y - 66, w * 0.35, y + 54 + sway, 0, y + 6);
    ctx.closePath();
    ctx.fill();
    ctx.strokeStyle = light;
    ctx.lineWidth = 1;
    ctx.stroke();
  }
}

function goldStars({ ctx, w, h, time, light }) {
  const stars = [[0.77, 0.29, 25], [0.86, 0.21, 6], [0.90, 0.25, 6], [0.91, 0.32, 6], [0.87, 0.37, 6]];
  for (const [x, y, radius] of stars) {
    const cx = w * x;
    const cy = h * y;
    ctx.globalAlpha = 0.55 + Math.sin(time * 0.79 + y * 9) * 0.13;
    halo(ctx, cx, cy, radius * 2.3, light);
    ctx.fillStyle = light;
    ctx.beginPath();
    for (let point = 0; point < 10; point++) {
      const angle = -Math.PI / 2 + point * turn / 10;
      const length = radius * (point % 2 === 0 ? 1 : 0.39);
      const px = cx + Math.cos(angle) * length;
      const py = cy + Math.sin(angle) * length;
      if (point === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.fill();
  }
}

function theme({ appearance }) {
  const dark = appearance === "dark";

  function style(palette, icon, ...layers) {
    const [paper, shade, ink, color, light] = palettes[palette][dark ? 1 : 0];
    return {
      cell: {
        subtitleColor: ink,
        background: ({ ctx, width, height, time }) => {
          const scale = Math.min(width, height) / 320;
          const w = width / scale;
          const h = height / scale;
          ctx.scale(scale, scale);

          const wash = ctx.createLinearGradient(0, 0, w * 0.60, h);
          wash.addColorStop(0, paper);
          wash.addColorStop(0.49, paper);
          wash.addColorStop(1, shade);
          ctx.fillStyle = wash;
          ctx.fillRect(0, 0, w, h);

          const frame = { ctx, w, h, time, ink, color, light };
          for (const paint of layers) {
            ctx.save();
            paint(frame);
            ctx.restore();
          }

          // 压低日期文字背后的画面反差，保留靠近边缘的插画细节。
          const isCell = Math.min(width, height) < 100;
          const veil = ctx.createLinearGradient(0, 0, 0, h);
          veil.addColorStop(0, paper + "0A");
          veil.addColorStop(0.23, paper + (dark ? "80" : "53"));
          veil.addColorStop(0.50, paper + (isCell ? "BA" : dark ? "99" : "78"));
          veil.addColorStop(0.84, paper + (dark ? "76" : "56"));
          veil.addColorStop(1, paper + "30");
          ctx.fillStyle = veil;
          ctx.fillRect(0, 0, w, h);
        }
      },
      badge: { icon, color: ink }
    };
  }

  return {
    version: 1,
    festivals: {
      newYearsDay: style("night", "sparkles", hills(0.84, 45), fireworks(2, 24, 0.24), waterways(0.84, 3)),
      springFestival: style("cinnabar", "sparkles", fireworks(3, 32, 0.29), rooftops),
      springFestivalEve: style("cinnabar", "flame.fill", hills(0.88, 32), rooftops, hangingLanterns),
      lanternFestival: style("sun", "sparkles", waterways(0.78, 5), floatingLanterns),
      qingming: style("rain", "cloud.rain", hills(0.73, 55, -1), willow, rainfall(20, 23, 0.28)),
      laborDay: style("jade", "leaf.fill", sun(0.71, 0.62, 32), hills(0.74, 40), furrows, stems("shoot", 6, 51)),
      dragonBoatFestival: style("lotus", "leaf.fill", hills(0.73, 44), waterways(0.73, 6), dragonBoat),
      midAutumnFestival: style("night", "moon.stars.fill", fullMoon, hills(0.73, 48), waterways(0.84, 3)),
      nationalDay: style("cinnabar", "flag.fill", ribbons, goldStars)
    },
    solarTerms: {
      startOfSpring: style("jade", "leaf", hills(0.79, 40), stems("shoot", 7, 51), springBranch(false)),
      rainWater: style("rain", "drop", waterways(0.71, 5), rainfall(23, 40, 0.32)),
      awakeningOfInsects: style("jade", "bolt.fill", hills(0.72, 51, -1), stems("shoot", 9, 66), springThunder),
      springEquinox: style("blossom", "sun.max", hills(0.81, 49), springBranch(true), petals),
      qingming: style("rain", "cloud.rain", hills(0.73, 55, -1), willow, rainfall(20, 23, 0.28)),
      grainRain: style("jade", "cloud.rain", furrows, stems("shoot", 11, 74), rainfall(17, 35, 0.27)),
      startOfSummer: style("lotus", "sun.max", sun(0.80, 0.29, 35), waterways(0.73), stems("shoot", 6, 69)),
      grainFull: style("sun", "leaf", hills(0.78, 42), stems("grain", 10, 81)),
      grainInEar: style("sun", "leaf.fill", furrows, stems("grain", 15, 115)),
      summerSolstice: style("sun", "sun.max", sun(0.74, 0.29, 58), hills(0.81, 42), waterways(0.69)),
      minorHeat: style("lotus", "sun.max", waterways(0.67, 6), lotus),
      majorHeat: style("sun", "flame.fill", sun(0.72, 0.54, 63), waterways(0.55, 7), fireflies),
      startOfAutumn: style("maple", "leaf", hills(0.77, 45, -1), mapleLeaves(8, 36)),
      endOfHeat: style("jade", "wind", hills(0.80, 55), waterways(0.69, 5), mapleLeaves(4, 85)),
      whiteDew: style("lotus", "drop", hills(0.84, 45), dew(false)),
      autumnEquinox: style("maple", "leaf.fill", sun(0.19, 0.44, 37), hills(0.74, 56, -1), mapleLeaves(14, 58)),
      coldDew: style("rain", "drop", waterways(0.77, 4), dew(true)),
      frostDescent: style("frost", "sparkles", hills(0.79, 48), frostCrystals(8)),
      startOfWinter: style("frost", "wind", hills(0.70, 66), stems("shoot", 6, 64), snowfall(11, 45, 0.10)),
      xiaoxue: style("frost", "snowflake", hills(0.79, 42, -1), snowfall(19, 19, 0.11)),
      majorSnow: style("frost", "snowflake", hills(0.74, 61), snowfall(44, 80, 0.17)),
      winterSolstice: style("night", "sun.max", sun(0.25, 0.67, 43), hills(0.79, 40, -1), snowfall(13, 18, 0.09)),
      minorCold: style("frost", "snowflake", waterways(0.78, 5), frostCrystals(5), snowfall(14, 26, 0.12)),
      majorCold: style("frost", "wind", hills(0.78, 71, -1), frostCrystals(7), snowfall(26, 127, 0.21))
    },
    schedules: [
      // 在此插入日程规则
    ]
  };
}
