import { createRoot, hydrateRoot } from 'react-dom/client'
import { BrowserRouter } from 'react-router'
import './styles/base.css'
import './developers/docs.css'
import { App } from './App'

const root = document.getElementById('root')!
const Docs = /^developers(?:\/|$)/.test(location.pathname.slice(import.meta.env.BASE_URL.length))
  ? (await import('./developers/Portal')).default
  : undefined
const app = (
  <BrowserRouter basename={import.meta.env.BASE_URL}>
    <App Docs={Docs} />
  </BrowserRouter>
)
if (root.hasChildNodes()) hydrateRoot(root, app)
else createRoot(root).render(app)
