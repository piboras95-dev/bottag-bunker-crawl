document.addEventListener('DOMContentLoaded', () => {
  const previewImg = document.getElementById('showcase-img');
  const previewCaption = document.getElementById('showcase-caption-text');
  const previewBadge = document.getElementById('showcase-badge');
  const tabButtons = document.querySelectorAll('.tab-btn');

  const views = {
    fp: {
      src: './assets/bunker_fpv.jpg',
      alt: 'Вид от первого лица: гофрированные руки робота с синими кольцами и ржавыми клешнями в бетонном бункере',
      caption: 'Две гофрированные руки-манипулятора перебирают по бетонному полу в стиле Gorilla Tag.',
      badge: '1-Е ЛИЦО · FOV 74°'
    },
    tp: {
      src: './assets/robot_turnaround.jpg',
      alt: 'Модель робота от третьего лица с разных ракурсов: бирюзовые глаза-очки, синяя полоса, гофрированные руки',
      caption: 'Вид со стороны: цилиндрическая голова с заклёпками, синяя полоса на корпусе и шарнирные клешни.',
      badge: '3-Е ЛИЦО · ОРБИТА 360°'
    }
  };

  tabButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      const mode = btn.dataset.view;
      if (!views[mode]) return;
      tabButtons.forEach((b) => {
        b.classList.toggle('active', b === btn);
        b.setAttribute('aria-selected', b === btn ? 'true' : 'false');
      });
      previewImg.style.opacity = '0.25';
      setTimeout(() => {
        previewImg.src = views[mode].src;
        previewImg.alt = views[mode].alt;
        previewCaption.textContent = views[mode].caption;
        previewBadge.textContent = views[mode].badge;
        previewImg.style.opacity = '1';
      }, 120);
    });
  });

  // Gentle download feedback toast
  const toast = document.getElementById('download-toast');
  let toastTimer = null;

  document.querySelectorAll('[data-dl-label]').forEach((link) => {
    link.addEventListener('click', () => {
      const label = link.dataset.dlLabel;
      toast.textContent = `Загрузка запущена: ${label}`;
      toast.classList.add('visible');
      clearTimeout(toastTimer);
      toastTimer = setTimeout(() => toast.classList.remove('visible'), 3600);
    });
  });
});
