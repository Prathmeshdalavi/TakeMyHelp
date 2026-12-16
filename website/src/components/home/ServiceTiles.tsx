'use client';

import { type CSSProperties, type PointerEvent, useEffect, useRef } from 'react';
import { SERVICES } from '../../content/site';

/** How far the panel leans towards the pointer, in degrees. */
const LEAN = 14;

/**
 * The service icons as a 3D panel: the tiles fly in, a wave of depth runs across them, the panel floats,
 * and it leans towards a mouse pointer. The motion lives in globals.css and is off for people who prefer
 * reduced motion. Decorative only: the services are listed as text further down the page.
 */
export function ServiceTiles() {
  const ref = useRef<HTMLDivElement>(null);

  // No point animating what has been scrolled away: it costs battery and makes scrolling less smooth.
  useEffect(() => {
    const stage = ref.current;
    if (!stage || !('IntersectionObserver' in window)) return;
    const observer = new IntersectionObserver(([entry]) => stage.toggleAttribute('data-paused', !entry.isIntersecting));
    observer.observe(stage);
    return () => observer.disconnect();
  }, []);

  function lean(event: PointerEvent<HTMLDivElement>) {
    if (event.pointerType === 'touch') return;
    const stage = event.currentTarget;
    const box = stage.getBoundingClientRect();
    const x = (event.clientX - box.left) / box.width;
    const y = (event.clientY - box.top) / box.height;
    stage.style.setProperty('--lean-x', `${(0.5 - y) * LEAN}deg`);
    stage.style.setProperty('--lean-y', `${(x - 0.5) * LEAN}deg`);
    stage.style.setProperty('--glare-x', `${x * 100}%`);
    stage.style.setProperty('--glare-y', `${y * 100}%`);
    stage.dataset.pointer = 'true';
  }

  function settle(event: PointerEvent<HTMLDivElement>) {
    const stage = event.currentTarget;
    stage.style.removeProperty('--lean-x');
    stage.style.removeProperty('--lean-y');
    delete stage.dataset.pointer;
  }

  return (
    <div ref={ref} aria-hidden="true" className="tiles-stage" onPointerMove={lean} onPointerLeave={settle}>
      <div className="tiles-lean">
        <ul className="tiles-panel grid grid-cols-3 gap-3 rounded-[2rem] bg-charcoal p-4 sm:p-6">
          {SERVICES.slice(0, 9).map(({ name, icon: Icon }, index) => {
            const accent = index % 4 === 0;
            const row = Math.floor(index / 3);
            const column = index % 3;
            return (
              <li
                key={name}
                className="tile-slot aspect-square"
                // The diagonal decides when a tile arrives and when the wave reaches it.
                style={{ '--step': row + column, '--index': index } as CSSProperties}
              >
                <div
                  className={`tile flex size-full items-center justify-center rounded-card ${accent ? 'tile-accent bg-brand text-charcoal' : 'bg-white/10 text-white'}`}
                >
                  <span className="tile-shine rounded-card" />
                  <Icon className="tile-icon size-9 sm:size-11" strokeWidth={1.5} />
                </div>
              </li>
            );
          })}
        </ul>
      </div>
    </div>
  );
}
