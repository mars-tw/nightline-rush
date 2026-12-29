const selected = document.getElementById('scene');
const thumbLinks = [...document.querySelectorAll('.thumbs a')];
for (const link of thumbLinks) {
  link.addEventListener('click', event => {
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    const name = link.querySelector('span').textContent;
    selected.src = link.href;
    selected.alt = name + '，' + link.dataset.copy;
    document.getElementById('full').href = link.href;
    document.getElementById('reading').textContent = name;
    document.getElementById('description').textContent = link.dataset.copy;
    for (const item of thumbLinks) item.setAttribute('aria-current', String(item === link));
  });
}
