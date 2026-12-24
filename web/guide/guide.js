// The copy button of both guides: copies the guide's link, or selects it
// when the browser refuses the clipboard. Its texts come from the page.
{
  const button = document.getElementById('copy');
  const link = document.getElementById('guide');
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(link.href);
      button.textContent = button.dataset.done;
    } catch {
      const range = document.createRange();
      range.selectNodeContents(link);
      getSelection().removeAllRanges();
      getSelection().addRange(range);
      button.textContent = button.dataset.failed;
    }
  });
}
