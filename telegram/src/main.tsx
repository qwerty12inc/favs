import React from 'react'
import ReactDOM from 'react-dom/client'
import 'leaflet/dist/leaflet.css'
import 'leaflet.markercluster/dist/MarkerCluster.css'
import './styles.css'
import App from './App'
import { tg, inTelegram } from './tg'

if (tg && inTelegram) {
  tg.ready()
  tg.expand()
  try {
    tg.disableVerticalSwipes?.() // the map needs vertical drags
  } catch {
    /* older clients */
  }
  document.documentElement.classList.add('in-telegram')
}

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>,
)
