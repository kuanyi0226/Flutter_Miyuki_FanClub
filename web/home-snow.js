// Static background: no recurring timers or composited snow layers.
window.setYukiHomeLayout = (active) => {
  document.documentElement.classList.toggle('home-layout', active);
  document.body.classList.toggle('home-layout', active);
  document.getElementById('flutter-app').classList.toggle('home-layout', active);
};
