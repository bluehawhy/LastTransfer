// Load the WebGL modules only for an active 3D battle view, not on the home screen.
window.LastTransfer3D = {
  mount(host, world, ready, failed) {
    host.style.cssText = 'width:100%;height:100%;pointer-events:none;overflow:hidden;position:relative;visibility:hidden';
    let closed = false, view, frame, camera;
    const timeout = setTimeout(() => fail(Error('3D startup timed out')), 15000);
    const dispose = () => {
      if (closed) return;
      closed = true;
      clearTimeout(timeout);
      view?.dispose();
      host.replaceChildren();
    };
    function fail(error) {
      if (closed) return;
      console.warn('City view unavailable:', error);
      dispose();
      failed();
    }
    import('./scene.js').then(async ({createCity}) => {
      if (closed) return;
      const pending = await createCity(host, JSON.parse(world), fail);
      if (closed) return pending.dispose();
      view = pending;
      if (camera) view.camera(...camera);
      if (frame) view.frame(frame);
      view.start(() => {
        clearTimeout(timeout);
        if (!closed) {
          host.style.visibility = 'visible';
          ready();
        }
      });
    }).catch(fail);
    return {
      frame(json) {
        if (closed) return;
        try { frame = JSON.parse(json); view?.frame(frame); } catch (e) { fail(e); }
      },
      camera(x, y, scale) {
        if (closed) return;
        camera = [x, y, scale];
        view?.camera(...camera);
      },
      dispose,
    };
  },
};
