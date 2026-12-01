// 四季线路图 · Calendar 自定义主题
// 每站按节气先后排列。路线坐标按月历窗口比例换算。
const routes = {
  spring: {
    label: "春", key: [0.052, 0.13],
    light: ["#27866D", "#235A4B", "#ECF8F1"],
    dark: ["#7AD3A6", "#B2E9CB", "#223833"],
    points: [[0.052, 0.42], [0.052, 0.25], [0.132, 0.166], [0.73, 0.166]],
    stops: [
      ["startOfSpring", "leaf"], ["rainWater", "drop"], ["awakeningOfInsects", "bolt.fill"],
      ["springEquinox", "sun.max"], ["qingming", "cloud.rain"], ["grainRain", "cloud.rain"]
    ]
  },
  summer: {
    label: "夏", key: [0.948, 0.13],
    light: ["#267EA5", "#255778", "#EDF7FB"],
    dark: ["#79C5F0", "#B4E0F6", "#223549"],
    points: [[0.769, 0.166], [0.875, 0.166], [0.948, 0.25], [0.948, 0.687]],
    stops: [
      ["startOfSummer", "sun.max"], ["grainFull", "leaf"], ["grainInEar", "leaf.fill"],
      ["summerSolstice", "sun.max"], ["minorHeat", "sun.max"], ["majorHeat", "flame.fill"]
    ]
  },
  autumn: {
    label: "秋", key: [0.948, 0.931],
    light: ["#B86329", "#7D431F", "#FFF4E8"],
    dark: ["#F4B879", "#F5D9AE", "#392F33"],
    points: [[0.948, 0.732], [0.862, 0.853], [0.30, 0.853]],
    stops: [
      ["startOfAutumn", "leaf"], ["endOfHeat", "wind"], ["whiteDew", "drop"],
      ["autumnEquinox", "leaf.fill"], ["coldDew", "drop"], ["frostDescent", "sparkles"]
    ]
  },
  winter: {
    label: "冬", key: [0.052, 0.931],
    light: ["#7668B9", "#514783", "#F4F1FC"],
    dark: ["#BAABFB", "#DED1FC", "#302E46"],
    points: [[0.259, 0.853], [0.136, 0.853], [0.052, 0.758], [0.052, 0.463]],
    stops: [
      ["startOfWinter", "wind"], ["xiaoxue", "snowflake"], ["majorSnow", "snowflake"],
      ["winterSolstice", "sun.max"], ["minorCold", "snowflake"], ["majorCold", "wind"]
    ]
  }
};

const festivals = [
  ["newYearsDay", "winter", 3, "sparkles"],
  ["springFestival", "spring", 0, "sparkles"],
  ["springFestivalEve", "winter", 5, "flame.fill"],
  ["lanternFestival", "spring", 1, "sparkles"],
  ["qingming", "spring", 4, "cloud.rain"],
  ["laborDay", "spring", 5, "leaf.fill"],
  ["dragonBoatFestival", "summer", 2, "leaf.fill"],
  ["midAutumnFestival", "autumn", 3, "moon.stars.fill"],
  ["nationalDay", "autumn", 4, "flag.fill"]
];

const mapStyles = {
  light: { paper: "#F5F8F7", grid: "#DCE6E5", link: "#9AAEAE", cap: "#FCFEFC" },
  dark: { paper: "#232B36", grid: "#364653", link: "#8494A7", cap: "#283340" }
};

const turn = Math.PI * 2;
const rideDuration = 1.85;

function pathGeometry(points) {
  const distances = [0];
  for (let i = 1; i < points.length; i++) {
    const [x, y] = points[i];
    const [previousX, previousY] = points[i - 1];
    distances.push(distances[i - 1] + Math.hypot(x - previousX, y - previousY));
  }
  return { points, distances, length: distances[distances.length - 1] };
}

function pointAt(path, distance) {
  const { points, distances, length } = path;
  if (distance <= 0) return points[0];
  if (distance >= length) return points[points.length - 1];
  const end = distances.findIndex((value) => value >= distance);
  const fraction = (distance - distances[end - 1]) / (distances[end] - distances[end - 1]);
  const [x, y] = points[end - 1];
  const [endX, endY] = points[end];
  return [x + fraction * (endX - x), y + fraction * (endY - y)];
}

function strokePath(ctx, path, distance, color, width, opacity) {
  if (distance <= 0) return;
  ctx.save();
  ctx.beginPath();
  ctx.moveTo(...path.points[0]);
  for (let i = 1; i < path.points.length && path.distances[i] < distance; i++) {
    ctx.lineTo(...path.points[i]);
  }
  ctx.lineTo(...pointAt(path, distance));
  ctx.lineCap = "round";
  ctx.lineJoin = "round";
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.globalAlpha = opacity;
  ctx.stroke();
  ctx.restore();
}

function ring(ctx, x, y, radius, fill, outline, width = 1.7) {
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, turn);
  ctx.fillStyle = fill;
  ctx.fill();
  ctx.lineWidth = width;
  ctx.strokeStyle = outline;
  ctx.stroke();
}

function transfer(ctx, x, y, radius, color, paper) {
  ring(ctx, x, y, radius, paper, color);
  ring(ctx, x, y, radius * 0.47, color, color, 0.6);
}

function mapGrid(ctx, w, h, grid) {
  ctx.strokeStyle = grid;
  ctx.lineWidth = 0.55;
  ctx.beginPath();
  for (let x = 17; x < w - 10; x += 17) {
    ctx.moveTo(x, 12);
    ctx.lineTo(x, h - 12);
  }
  for (let y = 17; y < h - 10; y += 17) {
    ctx.moveTo(12, y);
    ctx.lineTo(w - 12, y);
  }
  ctx.stroke();
}

function lineKey(ctx, line, w, h, color, isActive, cap) {
  const [x, y] = [line.key[0] * w, line.key[1] * h];
  ctx.save();
  ctx.globalAlpha = isActive ? 0.92 : 0.49;
  ctx.fillStyle = color;
  ctx.fillRect(x - 10, y - 7, 20, 14);
  ctx.fillStyle = cap;
  ctx.font = "600 10px system-ui, sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(line.label, x, y + 0.5);
  ctx.restore();
}

function drawDateStation({ ctx, width, height }, color, paper, isFestival) {
  ctx.fillStyle = paper;
  ctx.fillRect(0, 0, width, height);
  const size = Math.min(width, height);
  const x = width - size * 0.22;
  const y = height - size * 0.18;
  const shortRail = pathGeometry([[x - size * 0.17, height], [x - size * 0.06, y], [width, y]]);
  strokePath(ctx, shortRail, shortRail.length, color, 1.5, 0.72);
  if (isFestival) transfer(ctx, x, y, size * 0.084, color, paper);
  else ring(ctx, x, y, size * 0.074, paper, color, 1.4);
}

function drawTransfer(ctx, point, w, h, color, cap, completion) {
  const [x, y] = point;
  const dx = (w * 0.53 - x) * 0.37;
  const dy = (h * 0.52 - y) * 0.34;
  const terminal = [x + dx, y + dy];
  const branch = pathGeometry([point, [x + dx * 0.49, y + dy * 0.12], terminal]);
  const progress = Math.max(0, (completion - 0.68) / 0.32);
  ctx.save();
  ctx.setLineDash([4, 3]);
  strokePath(ctx, branch, branch.length, color, 2.3, 0.30);
  strokePath(ctx, branch, branch.length * progress, color, 2.3, 0.83);
  ctx.restore();
  transfer(ctx, ...terminal, 7.2, color, cap);
}

function drawMonthMap({ ctx, width, height, time, reduceMotion, finished }, appearance, routeID, targetStop, isFestival) {
  const scale = Math.min(width, height) / 320;
  const w = width / scale;
  const h = height / scale;
  const { paper, grid, link, cap } = mapStyles[appearance];
  ctx.scale(scale, scale);
  ctx.fillStyle = paper;
  ctx.fillRect(0, 0, w, h);
  mapGrid(ctx, w, h, grid);

  const lines = Object.entries(routes).map(([id, route]) => ({
    id,
    route,
    color: route[appearance][0],
    path: pathGeometry(route.points.map(([x, y]) => [w * x, h * y]))
  }));
  for (let i = 0; i < lines.length; i++) {
    const current = lines[i].path;
    const next = lines[(i + 1) % lines.length].path;
    const connector = pathGeometry([current.points[current.points.length - 1], next.points[0]]);
    strokePath(ctx, connector, connector.length, link, 2, 0.43);
  }

  const stationFraction = (index) => 0.11 + index * 0.153;
  const elapsed = reduceMotion ? 1 : Math.min(time / rideDuration, 1);
  const activation = elapsed * (2 - elapsed);
  for (const line of lines) {
    const { id, route, path, color } = line;
    const isActive = id === routeID;
    strokePath(ctx, path, path.length, color, 3.2, isActive ? 0.41 : 0.24);
    if (isActive) {
      const terminus = path.length * stationFraction(targetStop);
      const remaining = isFestival ? Math.min(1, activation / 0.68) : activation;
      strokePath(ctx, path, terminus, color, 4.5, 0.56);
      strokePath(ctx, path, terminus * remaining, color, 4.5, 0.92);
    }
    lineKey(ctx, route, w, h, color, isActive, cap);

    for (let index = 0; index < route.stops.length; index++) {
      const distance = path.length * stationFraction(index);
      const point = pointAt(path, distance);
      const isTarget = isActive && index === targetStop;
      if (isTarget) {
        const [x, y] = point;
        const radius = 7 + Math.sin(time * 2.25) * (1 - elapsed);
        ring(ctx, x, y, radius + 3.4, cap, color, 1.2);
        transfer(ctx, x, y, radius, color, cap);
        if (isFestival) drawTransfer(ctx, point, w, h, color, cap, activation);
      } else {
        ctx.save();
        ctx.globalAlpha = isActive && index < targetStop ? 0.91 : 0.60;
        ring(ctx, ...point, 3.5, cap, color, 1.45);
        ctx.restore();
      }
    }
  }
  if (elapsed === 1) return finished;
}

function theme({ appearance }) {
  const solarTerms = {};
  const festivalStyles = {};

  function style(routeID, stop, icon, isFestival) {
    const [color, ink, paper] = routes[routeID][appearance];
    return {
      cell: {
        subtitleColor: appearance === "dark" ? undefined : ink,
        background: (frame) => {
          if (frame.width >= 240 && frame.height >= 180) {
            return drawMonthMap(frame, appearance, routeID, stop, isFestival);
          }
          drawDateStation(frame, color, paper, isFestival);
          return frame.finished;
        }
      },
      badge: { color: ink, icon }
    };
  }

  for (const [routeID, route] of Object.entries(routes)) {
    for (const [index, [id, icon]] of route.stops.entries()) {
      solarTerms[id] = style(routeID, index, icon, false);
    }
  }
  for (const [id, routeID, stop, icon] of festivals) {
    festivalStyles[id] = style(routeID, stop, icon, true);
  }
  return {
    version: 1,
    festivals: festivalStyles,
    solarTerms,
    schedules: [
      // 在此插入日程规则
    ]
  };
}
