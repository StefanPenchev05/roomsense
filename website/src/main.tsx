import { createRoot, hydrateRoot } from 'react-dom/client'
import { BrowserRouter } from 'react-router'
import './styles/base.css'
import { App } from './App'

const root = document.getElementById('root')!
const app = (
  <BrowserRouter basename={import.meta.env.BASE_URL}>
    <App />
  </BrowserRouter>
)
if (root.hasChildNodes()) hydrateRoot(root, app)
else createRoot(root).render(app)
