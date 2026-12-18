// Only shows reminder notifications. Caches nothing.
self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  event.waitUntil(
    clients.matchAll({ type: "window", includeUncontrolled: true })
      .then((pages) => (pages[0] ? pages[0].focus() : clients.openWindow("/"))),
  );
});
