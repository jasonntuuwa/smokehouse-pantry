// Small slide-in messages ("toasts"). Usage: showToast('Added to cart')
const container = document.createElement('div');
container.className = 'toast-container';
container.setAttribute('popover', 'manual'); // popover layer keeps toasts above open dialogs
container.setAttribute('role', 'status');
container.setAttribute('aria-live', 'polite');
document.body.append(container);

export function showToast(message, duration = 2800) {
  const toast = document.createElement('div');
  toast.className = 'toast';
  toast.textContent = message;
  container.append(toast);

  try {
    // re-open the popover so the toast sits above any dialog opened since the last one
    if (container.matches(':popover-open')) container.hidePopover();
    container.showPopover();
  } catch {
    /* older browsers: toast still shows as a normal fixed element */
  }

  setTimeout(() => {
    toast.classList.add('hide');
    setTimeout(() => toast.remove(), 400); // after the fade-out animation
  }, duration);
}