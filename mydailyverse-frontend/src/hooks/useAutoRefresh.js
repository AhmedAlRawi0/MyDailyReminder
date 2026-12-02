/* Synced from mydailyhadith-frontend by mdr-landing/scripts/sync-design.py. */
import { useEffect } from 'react';
import moment from 'moment-timezone';

export default function useAutoRefresh(timeZone, action) {
  useEffect(() => {
    if (!action) return undefined;

    let active = true;
    let timer;
    function schedule() {
      const now = moment.tz(timeZone);
      const nextMidnight = now.clone().add(1, 'day').startOf('day');

      timer = setTimeout(async () => {
        try {
          await action();
        } catch (error) {
          console.error(error.message);
        } finally {
          if (active) schedule();
        }
      }, nextMidnight.diff(now));
    }

    schedule();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [timeZone, action]);
}
