const WaveStudy = (() => {
  const rules = /* WAVE_RULES */;
  const {step, range} = rules;
  const width = 540;
  const height = 340;
  const edges = [[0, 1], [1, 2], [2, 0]];
  const epsilon = 1e-8;

  function radius(front, time) {
    const distance = (time - front.start) * front.speed;
    const limit = front.returns ? 2 * range : range;
    if (distance < -epsilon || distance > limit + epsilon) return null;
    return Math.max(0, Math.min(distance, 2 * range - distance));
  }

  function separation(first, second) {
    return Math.hypot(first[0] - second[0], first[1] - second[1]);
  }

  function reflections([x, y]) {
    const images = [];
    if (x <= range) images.push([-x, y]);
    if (width - x <= range) images.push([2 * width - x, y]);
    if (y <= range) images.push([x, -y]);
    if (height - y <= range) images.push([x, 2 * height - y]);
    return images;
  }

  function emit(points, old, active, slots, center, volleys) {
    const fronts = [];
    function add(source, origin, start, edge = -1) {
      fronts.push({
        source, origin, start, edge, speed: step, returns: center,
        memory: slots[edge] === 'memory', mirror: slots[edge] === 'mirror',
      });
    }
    for (let beat = 0; beat < volleys; beat++) {
      for (let source = 0; source < active; source++) add(source, points[source], beat);
      edges.forEach(([first, second], edge) => {
        if (first >= active || second >= active) return;
        if (slots[edge] === 'memory' && beat === 0 && old && separation(old, points[second]) > epsilon) {
          add(second, old, beat, edge);
        }
        if (slots[edge] === 'mirror') {
          for (const source of [first, second]) {
            for (const image of reflections(points[source])) add(source, image, beat, edge);
          }
        }
      });
    }
    return fronts;
  }

  function legs(front, index) {
    const [x, y] = front.origin;
    const entry = Math.max(0, -x, -y, x - width, y - height);
    const travel = range / front.speed;
    const turn = front.start + travel;
    const delay = entry / front.speed;
    const result = [{index, start: front.start + delay, end: turn, speed: front.speed, offset: entry}];
    if (front.returns) {
      result.push({index, start: turn, end: turn + travel - delay, speed: -front.speed, offset: range});
    }
    return result;
  }

  function extent(leg, time) {
    return leg.offset + (time - leg.start) * leg.speed;
  }

  function contactWindow(first, second, distance) {
    const start = Math.max(first.start, second.start);
    const end = Math.min(first.end, second.end);
    if (end < start) return null;
    const a = extent(first, start);
    const b = extent(second, start);
    const relative = first.speed - second.speed;
    const constraints = [
      [a + b - distance, first.speed + second.speed],
      [distance - a + b, -relative],
      [distance + a - b, relative],
    ];
    let low = start;
    let high = end;
    for (const [value, slope] of constraints) {
      if (slope > 0) low = Math.max(low, start - value / slope);
      if (slope < 0) high = Math.min(high, start - value / slope);
      if (slope === 0 && value < -epsilon) return null;
    }
    return high + epsilon < low ? null : [low, Math.max(low, high)];
  }

  function calculate({points, old, target, slots, center, volleys, active, pair}) {
    const fronts = emit(points, old, active, slots, center, volleys);
    const tolerance = slots[pair] === 'wide' ? 56 : 28;
    const duration = Math.max(...fronts.map(front =>
      front.start + (front.returns ? 2 : 1) * range / front.speed
    ));
    const tracks = [];
    const [left, right] = edges[pair];
    if (left >= active || right >= active) {
      return {duration, fronts, tolerance, closest: null, hit: false, tracks};
    }
    let closest = null;
    let minimum = Infinity;

    function trace(first, second, distance, start, end, side) {
      const origin = fronts[first.index].origin;
      const other = fronts[second.index].origin;
      const axisX = (other[0] - origin[0]) / distance;
      const axisY = (other[1] - origin[1]) / distance;
      function pointAt(time) {
        const a = extent(first, time);
        const b = extent(second, time);
        const along = (distance * distance + (a - b) * (a + b)) / (2 * distance);
        const heightSquared = (a - along) * (a + along);
        const height = heightSquared < epsilon ? 0 : side * Math.sqrt(heightSquared);
        return [
          origin[0] + along * axisX - height * axisY,
          origin[1] + along * axisY + height * axisX,
          time,
        ];
      }

      function inside([x, y]) {
        return x >= 0 && x <= width && y >= 0 && y <= height;
      }

      function measure(point) {
        if (!inside(point)) return Infinity;
        const [x, y, time] = point;
        const squared = (x - target[0]) ** 2 + (y - target[1]) ** 2;
        if (squared < minimum - 1e-12 || (Math.abs(squared - minimum) <= 1e-12 && time < closest.t)) {
          minimum = squared;
          closest = {
            x, y, t: time, distance: Math.sqrt(squared),
            fronts: [first.index, second.index],
            returning: first.speed < 0 || second.speed < 0,
          };
        }
        return squared;
      }

      const track = [];
      const count = end - start < epsilon ? 0 : 96;
      let visibleTrack = [];
      let before = Infinity;
      let previous = Infinity;
      for (let index = 0; index <= count; index++) {
        const phase = count ? (1 - Math.cos(Math.PI * index / count)) / 2 : 0;
        const point = pointAt(start + phase * (end - start));
        track.push(point);
        const current = measure(point);
        if (index && (current === Infinity) !== (previous === Infinity)) {
          let inner = current < Infinity ? point : track[index - 1];
          let outer = current < Infinity ? track[index - 1] : point;
          for (let iteration = 0; iteration < 32; iteration++) {
            const middle = pointAt((inner[2] + outer[2]) / 2);
            if (inside(middle)) inner = middle;
            else outer = middle;
          }
          measure(inner);
          visibleTrack.push(inner);
          if (current === Infinity) {
            tracks.push(visibleTrack);
            visibleTrack = [];
          }
        }
        if (current < Infinity) visibleTrack.push(point);
        const localMinimum = previous < Infinity && previous <= before && previous <= current;
        const lastMinimum = index === count && current < previous;
        if (index && (localMinimum || lastMinimum)) {
          let low = track[Math.max(0, index - (lastMinimum ? 1 : 2))][2];
          let high = point[2];
          for (let iteration = 0; iteration < 45; iteration++) {
            const third = (high - low) / 3;
            const earlier = measure(pointAt(low + third));
            const later = measure(pointAt(high - third));
            if (earlier === Infinity && later === Infinity) {
              const focus = track[lastMinimum ? index : index - 1][2];
              low = Math.min(focus, low + third);
              high = Math.max(focus, high - third);
            } else if (earlier <= later) high -= third;
            else low += third;
          }
        }
        before = previous;
        previous = current;
      }
      if (visibleTrack.length) tracks.push(visibleTrack);
      const middle = track[count / 2];
      return Math.abs((middle[0] - origin[0]) * axisY - (middle[1] - origin[1]) * axisX) > epsilon;
    }

    const bySource = points.map(() => []);
    fronts.forEach((front, index) => {
      if (front.edge === -1 || front.edge === pair) bySource[front.source].push(...legs(front, index));
    });
    for (const first of bySource[left]) {
      for (const second of bySource[right]) {
        const distance = separation(fronts[first.index].origin, fronts[second.index].origin);
        if (distance <= epsilon || distance > 2 * range) continue;
        const interval = contactWindow(first, second, distance);
        if (!interval) continue;
        const [start, end] = interval;
        if (trace(first, second, distance, start, end, 1)) trace(first, second, distance, start, end, -1);
      }
    }
    return {duration, fronts, tolerance, closest, hit: minimum <= tolerance ** 2 + epsilon, tracks};
  }

  return {calculate, radius};
})();
