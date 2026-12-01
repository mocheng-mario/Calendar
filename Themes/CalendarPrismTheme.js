// 四季流光 · Calendar 自定义主题

const palettes = {
  blossom: { light: ["#FFF2F8", "#8A2255"], dark: ["#2C2031", "#FFADD6"], accents: ["#F347A3", "#AD5BF4", "#FFC196"] },
  jade:    { light: ["#EDFCF7", "#115B48"], dark: ["#192E2B", "#98F5D1"], accents: ["#00B998", "#2F98F4", "#D0F874"] },
  tide:    { light: ["#EEF8FF", "#214F83"], dark: ["#1D293D", "#A9E2FF"], accents: ["#25AFE9", "#6960F3", "#68EAD9"] },
  sun:     { light: ["#FFF6E9", "#793D18"], dark: ["#342821", "#FFDAA5"], accents: ["#FF8249", "#EF619F", "#FFE09B"] },
  maple:   { light: ["#FFF1EA", "#843B24"], dark: ["#332431", "#FFC4A3"], accents: ["#F6653F", "#CF3F8E", "#FFC653"] },
  ice:     { light: ["#EFF5FF", "#384A86"], dark: ["#202640", "#BFDAFF"], accents: ["#6975FF", "#A560ED", "#79ECFF"] },
  violet:  { light: ["#F8F1FF", "#663381"], dark: ["#28223D", "#E9CCFF"], accents: ["#9662FF", "#EF63C9", "#FFDB92"] },
  red:     { light: ["#FFF2F0", "#8F2936"], dark: ["#35242F", "#FFBDB9"], accents: ["#EF4A63", "#C23FA8", "#FFCE77"] }
};

const turn = Math.PI * 2;

function dot(ctx, x, y, radius) {
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, turn);
  ctx.fill();
}

function line(ctx, x, y, toX, toY) {
  ctx.beginPath();
  ctx.moveTo(x, y);
  ctx.lineTo(toX, toY);
  ctx.stroke();
}

function star(ctx, x, y, radius, points = 4, rotation = 0) {
  ctx.beginPath();
  for (let i = 0; i < points * 2; i++) {
    const angle = rotation - Math.PI / 2 + turn * i / (points * 2);
    const length = i % 2 === 0 ? radius : radius * (points === 5 ? 0.46 : 0.25);
    const px = x + Math.cos(angle) * length;
    const py = y + Math.sin(angle) * length;
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
  ctx.closePath();
  ctx.fill();
}

function glow(ctx, x, y, radius, color) {
  const light = ctx.createRadialGradient(x, y, 0, x, y, radius);
  light.addColorStop(0, color);
  light.addColorStop(0.42, color + "76");
  light.addColorStop(1, color + "00");
  ctx.fillStyle = light;
  dot(ctx, x, y, radius);
}

function paintCell({ ctx, width, height, time }, { paper, primary, secondary, highlight, dark }) {
  const edge = Math.min(width, height);
  const glass = ctx.createLinearGradient(0, height, width, 0);
  glass.addColorStop(0, primary);
  glass.addColorStop(0.23, paper);
  glass.addColorStop(0.68, paper);
  glass.addColorStop(1, secondary);
  ctx.fillStyle = glass;
  ctx.fillRect(0, 0, width, height);

  ctx.strokeStyle = highlight;
  ctx.lineWidth = 1;
  ctx.globalAlpha = 0.70;
  ctx.beginPath();
  ctx.moveTo(0, height * 0.76);
  ctx.quadraticCurveTo(edge * 0.16, height * 0.94, edge * 0.54, height);
  ctx.stroke();

  ctx.globalAlpha = (dark ? 0.80 : 0.90) + 0.10 * Math.sin(time * 2);
  ctx.fillStyle = dark ? highlight : secondary;
  star(ctx, width - edge * 0.20, height - edge * 0.20, edge * 0.105);
  dot(ctx, width - edge * 0.36, height - edge * 0.12, edge * 0.022);
}

function ribbon({ ctx, w, h, time, paper, primary, secondary, highlight, dark }, mirrored) {
  ctx.save();
  if (mirrored) {
    ctx.translate(w, h);
    ctx.rotate(Math.PI);
  }
  const wave = Math.sin(time * 0.53 + (mirrored ? 2 : 0)) * h * 0.035;
  const glass = ctx.createLinearGradient(w * 0.35, 0, w, h * 0.50);
  glass.addColorStop(0, primary + "00");
  glass.addColorStop(0.43, mirrored ? primary : secondary);
  glass.addColorStop(0.73, mirrored ? secondary : primary);
  glass.addColorStop(0.89, highlight);
  glass.addColorStop(1, primary + "00");

  ctx.beginPath();
  ctx.moveTo(w * 0.21, -h * 0.06);
  ctx.bezierCurveTo(w * 0.44, h * 0.12 + wave, w * 0.87, -h * 0.02, w * 0.96, h * 0.10);
  ctx.bezierCurveTo(w * 0.99, h * 0.16, w * 0.95, h * 0.28 + wave, w * 1.07, h * 0.43);
  ctx.lineTo(w * 1.05, h * 0.50);
  ctx.bezierCurveTo(w * 0.86, h * 0.29 + wave, w * 0.99, h * 0.17, w * 0.87, h * 0.14);
  ctx.bezierCurveTo(w * 0.68, h * 0.09, w * 0.55, h * 0.19 + wave, w * 0.21, -h * 0.06);
  ctx.closePath();
  ctx.fillStyle = glass;
  ctx.globalAlpha = dark ? 0.56 : 0.50;
  ctx.fill();
  ctx.lineWidth = 1.4;
  ctx.strokeStyle = glass;
  ctx.globalAlpha = 0.66;
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(w * 0.42, -h * 0.02);
  ctx.bezierCurveTo(w * 0.59, h * 0.12 + wave, w * 0.92, h * 0.02, w * 0.94, h * 0.14);
  ctx.bezierCurveTo(w * 0.97, h * 0.21, w * 0.90, h * 0.30, w * 1.03, h * 0.43);
  ctx.strokeStyle = dark ? highlight : paper;
  ctx.lineWidth = 0.9;
  ctx.stroke();
  ctx.restore();
}

function paintMonth({ ctx, width, height, time }, look, drawScene) {
  const scale = Math.min(width, height) / 340;
  const w = width / scale;
  const h = height / scale;
  const { paper, primary, secondary, dark } = look;
  ctx.scale(scale, scale);
  ctx.fillStyle = paper;
  ctx.fillRect(0, 0, w, h);

  ctx.globalAlpha = dark ? 0.32 : 0.41;
  glow(ctx, w * 0.89, h * 0.13, 235, primary);
  glow(ctx, w * 0.06, h * 0.94, 220, secondary);
  ctx.globalAlpha = 1;

  const frame = { ctx, w, h, time, ...look };
  ribbon(frame, false);
  ribbon(frame, true);
  ctx.save();
  drawScene(frame);
  ctx.restore();

  // 月历文字由 App 绘制。降低图案在日期区的反差，边缘保留亮色。
  const veil = ctx.createLinearGradient(0, 0, w, 0);
  veil.addColorStop(0, paper + "38");
  veil.addColorStop(0.30, paper + (dark ? "83" : "68"));
  veil.addColorStop(0.53, paper + "98");
  veil.addColorStop(0.81, paper + (dark ? "82" : "64"));
  veil.addColorStop(1, paper + "30");
  ctx.fillStyle = veil;
  ctx.fillRect(0, 0, w, h);
}

function fireworks(count) {
  return ({ ctx, w, h, time, primary, secondary, highlight, dark }) => {
    const bursts = [[0.78, 0.24, 60, 0.32], [0.18, 0.72, 45, 0.54], [0.88, 0.67, 49, 0.13]];
    for (let i = 0; i < count; i++) {
      const [x, y, radius, offset] = bursts[i];
      const phase = (time / (4.4 + i * 0.7) + offset) % 1;
      const bloom = 0.15 + 0.85 * (1 - (1 - phase) ** 2);
      const fade = Math.sin(phase * Math.PI);
      const cx = w * x;
      const cy = h * y;
      const falling = 32 * phase ** 2;
      ctx.globalAlpha = fade * 0.35;
      glow(ctx, cx, cy, radius * 1.50, i % 2 ? secondary : primary);
      ctx.lineCap = "round";
      for (let ray = 0; ray < 24; ray++) {
        const angle = turn * ray / 24 + i * 0.17;
        const reach = radius * bloom * (0.64 + (ray % 5) * 0.09);
        const dx = Math.cos(angle) * reach;
        const dy = Math.sin(angle) * reach;
        const color = [primary, secondary, highlight][ray % 3];
        ctx.globalAlpha = fade * 0.89;
        ctx.strokeStyle = color;
        ctx.lineWidth = ray % 3 === 0 ? 1.5 : 0.9;
        ctx.beginPath();
        ctx.moveTo(cx + dx * 0.39, cy + dy * 0.39 + falling * 0.26);
        ctx.quadraticCurveTo(cx + dx * 0.83, cy + dy * 0.78, cx + dx, cy + dy + falling);
        ctx.stroke();
        ctx.fillStyle = dark ? highlight : color;
        dot(ctx, cx + dx, cy + dy + falling, ray % 3 === 0 ? 1.9 : 1.1);
      }
    }
  };
}

function lanterns(floating) {
  return ({ ctx, w, h, time, primary, secondary, highlight, paper }) => {
    const anchors = [[0.14, 0.21, 22], [0.27, 0.09, 14], [0.82, 0.26, 29], [0.93, 0.11, 18], [0.74, 0.08, 13]];
    for (const [i, [x, y, radius]] of anchors.entries()) {
      const sway = Math.sin(time * 0.86 + i * 0.8);
      const cx = w * x + sway * (floating ? 12 : 4);
      const cy = h * (floating ? 0.27 + y * 1.7 : y) - (floating ? 23 * sway : 0);
      ctx.globalAlpha = 0.70;
      glow(ctx, cx, cy, radius * 2.5, highlight);
      ctx.strokeStyle = floating ? primary : secondary;
      ctx.lineWidth = 1;
      if (!floating) line(ctx, w * x, 0, cx, cy - radius * 0.76);

      const silk = ctx.createLinearGradient(cx - radius, cy, cx + radius, cy);
      silk.addColorStop(0, secondary);
      silk.addColorStop(0.53, highlight);
      silk.addColorStop(1, primary);
      ctx.fillStyle = silk;
      ctx.globalAlpha = 0.97;
      ctx.beginPath();
      ctx.ellipse(cx, cy, radius, radius * 0.72, 0, 0, turn);
      ctx.fill();
      ctx.strokeStyle = paper;
      ctx.globalAlpha = 0.53;
      for (const rib of [0.34, 0.68]) {
        ctx.beginPath();
        ctx.ellipse(cx, cy, radius * rib, radius * 0.72, 0, 0, turn);
        ctx.stroke();
      }
      ctx.globalAlpha = 0.86;
      ctx.fillStyle = secondary;
      ctx.fillRect(cx - radius * 0.37, cy - radius * 0.80, radius * 0.74, 3);
      ctx.fillRect(cx - radius * 0.37, cy + radius * 0.66, radius * 0.74, 3);
      ctx.strokeStyle = primary;
      line(ctx, cx, cy + radius * 0.72, cx + sway * 3, cy + radius * 1.16);
      ctx.fillStyle = highlight;
      dot(ctx, cx + sway * 3, cy + radius * 1.16, 2.2);
    }
  };
}

function orbitingLights({ ctx, w, h, time, primary, secondary, highlight, dark }, isMoon) {
  const x = w * 0.77;
  const y = h * 0.32 + Math.sin(time * 0.52) * 4;
  const radius = isMoon ? 49 : 43;
  ctx.globalAlpha = 0.72;
  glow(ctx, x, y, radius * 2.6, isMoon ? secondary : primary);

  const sphere = ctx.createLinearGradient(x - radius, y - radius, x + radius * 0.64, y + radius);
  sphere.addColorStop(0, "#FFF2D4");
  sphere.addColorStop(0.48, highlight);
  sphere.addColorStop(1, isMoon ? "#E9AD91" : primary);
  ctx.fillStyle = sphere;
  ctx.globalAlpha = 1;
  dot(ctx, x, y, radius);

  if (isMoon) {
    ctx.fillStyle = "#A7729B";
    ctx.globalAlpha = 0.16;
    for (const [dx, dy, size] of [[-14, 13, 12], [-25, -14, 8], [13, -23, 11], [22, 16, 5]]) {
      dot(ctx, x + dx, y + dy, size);
    }
  }

  ctx.lineWidth = 1.2;
  for (let i = 0; i < 3; i++) {
    const orbit = radius + 12 + 10 * i;
    const angle = time * (0.49 - 0.08 * i) + i * 2.36 + 0.6;
    ctx.globalAlpha = 0.43;
    ctx.strokeStyle = i === 1 ? primary : secondary;
    ctx.beginPath();
    ctx.arc(x, y, orbit, angle - 1.55, angle + 1.30);
    ctx.stroke();
    ctx.globalAlpha = 0.93;
    ctx.fillStyle = dark ? highlight : primary;
    star(ctx, x + Math.cos(angle) * orbit, y + Math.sin(angle) * orbit, 4 + i * 1.4);
  }
}

function waves({ ctx, w, h, time, primary, secondary, highlight }, level) {
  const water = ctx.createLinearGradient(w * 0.12, 0, w * 0.96, 0);
  water.addColorStop(0, secondary + "00");
  water.addColorStop(0.42, secondary);
  water.addColorStop(0.73, primary);
  water.addColorStop(1, highlight);
  ctx.strokeStyle = water;
  for (let i = 0; i < 5; i++) {
    const y = h * level + i * 11;
    const swell = Math.sin(time * 0.92 + i * 0.64) * 9;
    ctx.globalAlpha = 0.55 - i * 0.07;
    ctx.lineWidth = i % 2 === 0 ? 1.8 : 0.8;
    ctx.beginPath();
    ctx.moveTo(w * 0.08, y + 10);
    ctx.bezierCurveTo(w * 0.41, y + 30 + swell, w * 0.63, y - 51 - swell, w, y - 3);
    ctx.stroke();
  }
}

function rain(count) {
  return (frame) => {
    const { ctx, w, h, time, primary, secondary, highlight } = frame;
    waves(frame, 0.77);
    ctx.lineCap = "round";
    for (let i = 0; i < count; i++) {
      const phase = (time * (0.28 + i % 4 * 0.05) + i * 0.618) % 1;
      const x = w * (0.56 + (i * 19 % 37) / 75) - 35 * phase;
      const y = phase * (h + 30) - 16;
      const length = 10 + i % 5 * 5;
      ctx.globalAlpha = 0.65 * Math.sin(phase * Math.PI);
      ctx.lineWidth = i % 3 ? 1 : 1.8;
      ctx.strokeStyle = i % 2 ? primary : secondary;
      line(ctx, x, y, x + length * 0.36, y - length);
      if (i % 4 === 0) {
        ctx.fillStyle = highlight;
        dot(ctx, x, y, 1.9);
      }
    }
  };
}

function garden(kind, density) {
  return ({ ctx, w, h, time, primary, secondary, highlight }) => {
    ctx.lineCap = "round";
    for (let i = 0; i < density; i++) {
      const x = w * (0.60 + i / density * 0.38);
      const length = 27 + i * 19 % 91;
      const sway = 19 + Math.sin(time * 0.83 + i * 0.62) * 11;
      const y = h - 16 - length;
      ctx.globalAlpha = 0.60;
      ctx.strokeStyle = i % 2 ? primary : secondary;
      ctx.lineWidth = i % 3 ? 1.2 : 2.1;
      ctx.beginPath();
      ctx.moveTo(x - 27, h + 8);
      ctx.quadraticCurveTo(x - 21, y + length * 0.28, x + sway, y);
      ctx.stroke();

      ctx.globalAlpha = 0.78;
      ctx.fillStyle = i % 2 ? primary : secondary;
      if (kind === "flower") {
        for (let petal = 0; petal < 5; petal++) {
          const angle = turn * petal / 5 + sway * 0.03;
          dot(ctx, x + sway + Math.cos(angle) * 6, y + Math.sin(angle) * 6, 4 + i % 3);
        }
        ctx.fillStyle = highlight;
        dot(ctx, x + sway, y, 3.4);
      } else {
        const pairs = kind === "grain" ? 4 : 2;
        for (let pair = 0; pair < pairs; pair++) {
          const cx = x + sway - 4 - pair * 5;
          const cy = y + 4 + pair * 8;
          ctx.beginPath();
          ctx.ellipse(cx + 5, cy, 8, 2.8, -0.58, 0, turn);
          ctx.ellipse(cx - 4, cy - 4, 2.8, 7, -0.45, 0, turn);
          ctx.fill();
        }
        ctx.fillStyle = highlight;
        dot(ctx, x + sway, y, 2.4);
      }
    }
  };
}

function leaves(count) {
  return ({ ctx, w, h, time, primary, secondary, highlight }) => {
    for (let i = 0; i < count; i++) {
      const phase = (time * (0.079 + i % 4 * 0.014) + i * 0.618) % 1;
      const x = w * (0.59 + (i * 7 % 17) / 43) - 46 * phase + Math.sin(time + i) * 12;
      const y = (h + 48) * phase - 24;
      const size = 5 + i % 4 * 2.3;
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(i + phase * 2 + 0.3 * Math.sin(time + i));
      ctx.globalAlpha = 0.86 * Math.sin(phase * Math.PI);
      ctx.fillStyle = [primary, secondary, highlight][i % 3];
      ctx.beginPath();
      ctx.moveTo(0, size * 0.55);
      ctx.lineTo(-size, size * 0.17);
      ctx.lineTo(-size * 0.60, -size * 0.08);
      ctx.lineTo(-size * 0.88, -size * 0.63);
      ctx.lineTo(-size * 0.22, -size * 0.42);
      ctx.lineTo(0, -size);
      ctx.lineTo(size * 0.22, -size * 0.42);
      ctx.lineTo(size * 0.88, -size * 0.63);
      ctx.lineTo(size * 0.60, -size * 0.08);
      ctx.lineTo(size, size * 0.17);
      ctx.closePath();
      ctx.fill();
      ctx.strokeStyle = highlight;
      ctx.lineWidth = 0.9;
      line(ctx, 0, -size * 0.56, 0, size * 0.88);
      ctx.restore();
    }
  };
}

function snow(count, crystalSize) {
  return ({ ctx, w, h, time, primary, secondary, highlight, dark }) => {
    for (let i = 0; i < count; i++) {
      const phase = (i * 0.618 + time * (0.042 + i % 5 * 0.014)) % 1;
      const x = w * (0.06 + (i * 23 % 47) / 50) + 14 * Math.sin(time * 0.82 + i);
      const y = (h + 52) * phase - 26;
      ctx.globalAlpha = (i % 4 === 0 ? 0.85 : 0.66) * Math.sin(phase * Math.PI);
      ctx.fillStyle = dark ? highlight : primary;
      if (i % 4 !== 0) {
        dot(ctx, x, y, 0.9 + i % 5 * 0.42);
        continue;
      }

      const radius = crystalSize * (0.56 + (i % 7) * 0.085);
      const rotation = Math.sin(time * 0.36 + i) * 0.75;
      ctx.strokeStyle = i % 3 ? primary : secondary;
      ctx.lineWidth = 1.25;
      ctx.lineCap = "round";
      ctx.beginPath();
      for (let arm = 0; arm < 6; arm++) {
        const angle = rotation + turn * arm / 6;
        const dx = Math.cos(angle) * radius;
        const dy = Math.sin(angle) * radius;
        ctx.moveTo(x, y);
        ctx.lineTo(x + dx, y + dy);
        ctx.moveTo(x + dx * 0.60 - dy * 0.23, y + dy * 0.60 + dx * 0.23);
        ctx.lineTo(x + dx * 0.78, y + dy * 0.78);
        ctx.lineTo(x + dx * 0.60 + dy * 0.23, y + dy * 0.60 - dx * 0.23);
      }
      ctx.stroke();
      dot(ctx, x, y, 1.75);
    }
  };
}

function auroraSnow(frame) {
  const { ctx, w, h, time, primary, secondary, highlight } = frame;
  const spectrum = ctx.createLinearGradient(w * 0.20, 0, w, h * 0.28);
  spectrum.addColorStop(0, primary + "00");
  spectrum.addColorStop(0.32, secondary);
  spectrum.addColorStop(0.64, highlight);
  spectrum.addColorStop(0.88, primary);
  spectrum.addColorStop(1, secondary + "00");
  ctx.strokeStyle = spectrum;
  for (let i = 0; i < 4; i++) {
    const y = h * (0.11 + i * 0.028);
    const sway = Math.sin(time * 0.55 + i * 0.29) * h * 0.064;
    ctx.globalAlpha = 0.51 - i * 0.08;
    ctx.lineWidth = 10 - i * 2.7;
    ctx.beginPath();
    ctx.moveTo(w * 0.16, y + h * 0.17);
    ctx.bezierCurveTo(w * 0.44, y + h * 0.22, w * 0.54, y - h * 0.19 + sway, w * 0.75, y + sway);
    ctx.quadraticCurveTo(w * 0.93, y + h * 0.13, w * 1.04, y - h * 0.03);
    ctx.stroke();
  }
}

function dragonBoat(frame) {
  const { ctx, w, h, time, primary, secondary, highlight } = frame;
  waves(frame, 0.74);
  const x = w * 0.71 + Math.sin(time * 0.63) * 12;
  const y = h * 0.75 + Math.sin(time * 1.36) * 4;
  ctx.translate(x, y);
  ctx.globalAlpha = 0.89;
  ctx.fillStyle = primary;
  ctx.strokeStyle = highlight;
  ctx.lineWidth = 2.7;
  ctx.beginPath();
  ctx.moveTo(-64, -17);
  ctx.quadraticCurveTo(-46, 6, 30, -3);
  ctx.quadraticCurveTo(48, -5, 53, -23);
  ctx.quadraticCurveTo(58, -44, 69, -40);
  ctx.lineTo(81, -34);
  ctx.lineTo(70, -29);
  ctx.quadraticCurveTo(68, 4, 45, 12);
  ctx.quadraticCurveTo(-40, 24, -64, -17);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();
  ctx.fillStyle = highlight;
  dot(ctx, 70, -36, 2.2);
  ctx.strokeStyle = secondary;
  ctx.lineWidth = 2.1;
  ctx.lineCap = "round";
  for (let i = 0; i < 7; i++) {
    const oar = -38 + i * 12;
    line(ctx, oar, 0, oar - 10 + 6 * Math.sin(time * 2.15 + i * 0.41), 23);
  }
}

function jubilee(frame) {
  const { ctx, w, h, time, primary, secondary, highlight, dark } = frame;
  const silk = ctx.createLinearGradient(w * 0.11, 0, w, 0);
  silk.addColorStop(0, primary);
  silk.addColorStop(0.62, secondary);
  silk.addColorStop(1, highlight);
  ctx.strokeStyle = silk;
  ctx.lineCap = "round";
  for (let i = 0; i < 3; i++) {
    const y = h * (0.89 + i * 0.052);
    ctx.globalAlpha = 0.59 - i * 0.12;
    ctx.lineWidth = 9 - i * 3;
    ctx.beginPath();
    ctx.moveTo(-10, y + 17);
    ctx.bezierCurveTo(w * 0.34, y + 25 * Math.sin(time + i * 0.3), w * 0.73, y - 103, w + 10, y - 74);
    ctx.stroke();
  }

  const stars = [[0.80, 0.27, 32], [0.68, 0.21, 9], [0.90, 0.20, 8], [0.92, 0.34, 13], [0.70, 0.39, 7]];
  for (const [x, y, size] of stars) {
    ctx.globalAlpha = 0.49;
    glow(ctx, w * x, h * y, size * 2.4, highlight);
    ctx.globalAlpha = 0.89;
    ctx.fillStyle = dark ? highlight : primary;
    star(ctx, w * x, h * y, size, 5, Math.sin(time * 0.59 + x * 7) * 0.28);
  }
}

function theme({ appearance }) {
  const dark = appearance === "dark";

  function style(palette, icon, drawScene) {
    const [paper, ink] = dark ? palette.dark : palette.light;
    const [primary, secondary, highlight] = palette.accents;
    const look = { paper, primary, secondary, highlight, dark };
    return {
      cell: {
        // 深色外观下，App 的「今天」仍使用浅色底板，沿用它的文字配色。
        subtitleColor: dark ? undefined : ink,
        background: (frame) => {
          // App 使用同一规则绘制日期格、主题预览和整个月历。
          if (frame.width >= 240 && frame.height >= 180) paintMonth(frame, look, drawScene);
          else paintCell(frame, look);
        }
      },
      badge: { color: ink, icon }
    };
  }

  const { blossom, jade, tide, sun, maple, ice, violet, red } = palettes;
  const heavySnow = snow(41, 22);
  return {
    version: 1,
    festivals: {
      newYearsDay:        style(violet, "sparkles", fireworks(2)),
      springFestival:     style(red, "sparkles", fireworks(3)),
      springFestivalEve:  style(red, "flame.fill", lanterns(false)),
      lanternFestival:    style(sun, "sparkles", lanterns(true)),
      qingming:          style(jade, "cloud.rain", rain(18)),
      laborDay:          style(jade, "leaf.fill", garden("grain", 11)),
      dragonBoatFestival: style(jade, "leaf.fill", dragonBoat),
      midAutumnFestival:  style(violet, "moon.stars.fill", (frame) => orbitingLights(frame, true)),
      nationalDay:       style(red, "flag.fill", jubilee)
    },
    solarTerms: {
      startOfSpring:       style(jade, "leaf", garden("sprout", 9)),
      rainWater:           style(tide, "drop", rain(16)),
      awakeningOfInsects: style(violet, "bolt.fill", rain(27)),
      springEquinox:      style(blossom, "sun.max", garden("flower", 12)),
      qingming:           style(jade, "cloud.rain", rain(18)),
      grainRain:          style(jade, "cloud.rain", rain(24)),
      startOfSummer:      style(jade, "sun.max", garden("flower", 9)),
      grainFull:          style(sun, "leaf", garden("grain", 9)),
      grainInEar:         style(sun, "leaf.fill", garden("grain", 14)),
      summerSolstice:     style(sun, "sun.max", (frame) => orbitingLights(frame, false)),
      minorHeat:          style(tide, "sun.max", (frame) => waves(frame, 0.70)),
      majorHeat:          style(maple, "flame.fill", (frame) => orbitingLights(frame, false)),
      startOfAutumn:      style(sun, "leaf", leaves(11)),
      endOfHeat:          style(jade, "wind", leaves(9)),
      whiteDew:           style(jade, "drop", rain(9)),
      autumnEquinox:      style(maple, "leaf.fill", leaves(19)),
      coldDew:            style(tide, "drop", rain(11)),
      frostDescent:       style(ice, "sparkles", snow(15, 24)),
      startOfWinter:      style(tide, "wind", snow(12, 10)),
      xiaoxue:            style(ice, "snowflake", snow(22, 12)),
      majorSnow:          style(ice, "snowflake", (frame) => {
        auroraSnow(frame);
        heavySnow(frame);
      }),
      winterSolstice:     style(violet, "sun.max", (frame) => orbitingLights(frame, false)),
      minorCold:          style(tide, "snowflake", snow(25, 17)),
      majorCold:          style(ice, "wind", snow(32, 29))
    },
    schedules: [
      // 在此插入日程规则
    ]
  };
}
