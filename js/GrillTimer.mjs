const RING_LENGTH = 2 * Math.PI * 54; // circumference of the SVG ring (r = 54)

export default class GrillTimer {
  constructor() {
    this.dialog = document.getElementById('timer-panel');
    this.toggleBtn = document.getElementById('timer-toggle-btn');
    this.ring = document.getElementById('timer-ring-progress');
    this.display = document.getElementById('timer-display');
    this.minutesInput = document.getElementById('timer-minutes');
    this.startBtn = document.getElementById('timer-start-btn');
    this.resetBtn = document.getElementById('timer-reset-btn');
    this.closeBtn = document.getElementById('timer-close-btn');

    this.total = 10 * 60000;   // milliseconds
    this.remaining = this.total;
    this.endTime = 0;
    this.intervalId = null;

    this.ring.style.strokeDasharray = RING_LENGTH;
    this.toggleBtn.addEventListener('click', () => this.dialog.showModal());
    this.closeBtn.addEventListener('click', () => this.dialog.close());
    this.startBtn.addEventListener('click', () => (this.running ? this.pause() : this.start()));
    this.resetBtn.addEventListener('click', () => this.setDuration(this.total / 60000));
    this.minutesInput.addEventListener('change', () => this.setDuration(Number(this.minutesInput.value)));
    document.querySelectorAll('.timer-preset').forEach((btn) => {
      btn.addEventListener('click', () => this.setDuration(Number(btn.dataset.min)));
    });
    this.render();
  }

  get running() {
    return this.intervalId !== null;
  }

  setDuration(minutes) {
    const mins = Math.min(Math.max(minutes || 10, 1), 600); // clamp 1 to 600
    this.stop();
    this.total = mins * 60000;
    this.remaining = this.total;
    this.minutesInput.value = mins;
    this.dialog.classList.remove('done');
    this.render();
  }

  start() {
    if (this.remaining <= 0) this.remaining = this.total;
    this.dialog.classList.remove('done');
    this.endTime = Date.now() + this.remaining; // end timestamp keeps time accurate
    this.intervalId = setInterval(() => this.tick(), 250);
    this.render();
  }

  pause() {
    this.remaining = Math.max(0, this.endTime - Date.now());
    this.stop();
    this.render();
  }

  stop() {
    clearInterval(this.intervalId);
    this.intervalId = null;
  }

  tick() {
    this.remaining = Math.max(0, this.endTime - Date.now());
    if (this.remaining === 0) this.finish();
    this.render();
  }

  finish() {
    this.stop();
    this.dialog.classList.add('done');
    if (!this.dialog.open) this.dialog.showModal(); // bring the timer back on screen
    this.beep();
  }

  // Three short beeps (Web Audio); fails quietly if audio is blocked
  beep() {
    try {
      const ctx = new AudioContext();
      [0, 0.3, 0.6].forEach((delay) => {
        const osc = ctx.createOscillator();
        osc.frequency.value = 880;
        osc.connect(ctx.destination);
        osc.start(ctx.currentTime + delay);
        osc.stop(ctx.currentTime + delay + 0.18);
      });
    } catch {
      /* audio not available */
    }
  }

  format(ms) {
    const seconds = Math.ceil(ms / 1000);
    const m = String(Math.floor(seconds / 60)).padStart(2, '0');
    const s = String(seconds % 60).padStart(2, '0');
    return `${m}:${s}`;
  }

  render() {
    const text = this.remaining === 0 ? 'Done!' : this.format(this.remaining);
    this.display.textContent = text;
    this.ring.style.strokeDashoffset = RING_LENGTH * (1 - this.remaining / this.total);
    this.startBtn.textContent = this.running ? 'Pause' : 'Start';
    // header button shows the countdown while it runs
    this.toggleBtn.textContent = this.running ? `\u23F1 ${text}` : '\u23F1 Timer';
  }
}