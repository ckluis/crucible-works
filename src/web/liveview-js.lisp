;;;; web/liveview-js.lisp — Client-side JavaScript for Scry LiveView
(in-package :crucible-works)

(defun liveview-js ()
  "Return the minimal LiveView client JS (~200 lines).
Handles WebSocket connection, event dispatch, DOM patching, and reconnection.
Note: innerHTML is used intentionally for server-rendered HTML patches from our
own Scry engine — this is the standard LiveView pattern (Phoenix, Livewire, etc.)."
  "
(function() {
  'use strict';

  // --- Configuration ---
  var HEARTBEAT_INTERVAL = 30000;
  var RECONNECT_BASE_MS = 1000;
  var MAX_RECONNECT_MS = 30000;

  // --- State ---
  var socket = null;
  var heartbeatTimer = null;
  var reconnectAttempts = 0;
  var viewName = null;
  var containerId = null;

  // --- WebSocket lifecycle ---

  function connect(view, container, params) {
    viewName = view;
    containerId = container;
    var proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
    var url = proto + '//' + location.host + '/live/' + view;
    if (params) url += '?' + new URLSearchParams(params).toString();

    socket = new WebSocket(url);
    socket.onopen = onOpen;
    socket.onclose = onClose;
    socket.onmessage = onMessage;
    socket.onerror = function() {};
  }

  function onOpen() {
    reconnectAttempts = 0;
    startHeartbeat();
  }

  function onClose() {
    stopHeartbeat();
    var delay = Math.min(RECONNECT_BASE_MS * Math.pow(2, reconnectAttempts), MAX_RECONNECT_MS);
    reconnectAttempts++;
    setTimeout(function() { connect(viewName, containerId); }, delay);
  }

  function onMessage(evt) {
    var msg;
    try { msg = JSON.parse(evt.data); } catch(e) { return; }
    if (!Array.isArray(msg) || msg.length < 2) return;

    var type = msg[0];
    if (type === 'patch') {
      applyPatches(msg[1]);
    } else if (type === 'redirect') {
      window.location.href = msg[1];
    }
  }

  // --- Heartbeat ---

  function startHeartbeat() {
    stopHeartbeat();
    heartbeatTimer = setInterval(function() {
      if (socket && socket.readyState === WebSocket.OPEN) {
        socket.send(JSON.stringify(['heartbeat', 'ping']));
      }
    }, HEARTBEAT_INTERVAL);
  }

  function stopHeartbeat() {
    if (heartbeatTimer) { clearInterval(heartbeatTimer); heartbeatTimer = null; }
  }

  // --- DOM Patching ---
  // Uses server-rendered HTML from our own Scry engine (trusted source)

  function getContainer() {
    return document.getElementById(containerId || 'scry-root');
  }

  function nodeAtPath(root, path) {
    var node = root;
    for (var i = 0; i < path.length; i++) {
      if (!node || !node.childNodes) return null;
      node = node.childNodes[path[i]];
    }
    return node;
  }

  function createNodeFromHtml(html) {
    var tmp = document.createElement('template');
    tmp.innerHTML = html;
    return tmp.content.firstChild;
  }

  function applyPatches(patches) {
    var root = getContainer();
    if (!root) return;

    for (var i = 0; i < patches.length; i++) {
      var p = patches[i];
      var type = p[0], path = p[1];
      var target;

      if (type === 'replace') {
        if (path.length === 0) {
          // Full root replace — server-rendered content from Scry engine
          root.innerHTML = p[2];
        } else {
          target = nodeAtPath(root, path);
          if (target && target.parentNode) {
            var newNode = createNodeFromHtml(p[2]);
            if (newNode) target.parentNode.replaceChild(newNode, target);
          }
        }
      } else if (type === 'insert') {
        var parent = path.length > 1 ? nodeAtPath(root, path.slice(0, -1)) : root;
        if (parent) {
          var newChild = createNodeFromHtml(p[2]);
          var idx = path[path.length - 1];
          if (newChild) {
            if (idx >= parent.childNodes.length) {
              parent.appendChild(newChild);
            } else {
              parent.insertBefore(newChild, parent.childNodes[idx]);
            }
          }
        }
      } else if (type === 'remove') {
        target = nodeAtPath(root, path);
        if (target && target.parentNode) target.parentNode.removeChild(target);
      } else if (type === 'update-text') {
        target = nodeAtPath(root, path);
        if (target) target.textContent = p[2];
      } else if (type === 'update-attrs') {
        target = nodeAtPath(root, path);
        if (target && target.setAttribute) {
          var attrs = p[2];
          for (var key in attrs) {
            if (attrs[key] === null) {
              target.removeAttribute(key);
            } else {
              target.setAttribute(key, attrs[key]);
            }
          }
        }
      }
    }
  }

  // --- Event binding ---

  function sendEvent(eventName, payload) {
    if (socket && socket.readyState === WebSocket.OPEN) {
      socket.send(JSON.stringify(['event', eventName, payload || {}]));
    }
  }

  // Delegate event handling to scry- attributes
  document.addEventListener('click', function(e) {
    var el = e.target.closest('[scry-click]');
    if (el) {
      e.preventDefault();
      var evt = el.getAttribute('scry-click');
      var val = el.getAttribute('scry-value') || '';
      sendEvent(evt, {value: val});
    }
  });

  document.addEventListener('submit', function(e) {
    var form = e.target.closest('[scry-submit]');
    if (form) {
      e.preventDefault();
      var evt = form.getAttribute('scry-submit');
      var data = {};
      var formData = new FormData(form);
      formData.forEach(function(v, k) { data[k] = v; });
      sendEvent(evt, data);
    }
  });

  var debounceTimers = {};
  document.addEventListener('input', function(e) {
    var el = e.target.closest('[scry-change]');
    if (el) {
      var evt = el.getAttribute('scry-change');
      var debounce = parseInt(el.getAttribute('scry-debounce') || '300', 10);
      if (debounceTimers[evt]) clearTimeout(debounceTimers[evt]);
      debounceTimers[evt] = setTimeout(function() {
        sendEvent(evt, {value: el.value});
      }, debounce);
    }
  });

  // --- Island auto-discovery ---
  // Scan for data-scry-island elements and connect each as an independent LiveView

  document.addEventListener('DOMContentLoaded', function() {
    document.querySelectorAll('[data-scry-island]').forEach(function(el) {
      var view = el.getAttribute('data-scry-island');
      var params = {};
      try { params = JSON.parse(el.getAttribute('data-scry-params') || '{}'); } catch(e) {}
      el.id = el.id || ('scry-island-' + Math.random().toString(36).substr(2, 9));
      Scry.connect(view, el.id, params);
    });
  });

  // --- Public API ---
  window.Scry = {
    connect: connect,
    sendEvent: sendEvent
  };
})();
")
