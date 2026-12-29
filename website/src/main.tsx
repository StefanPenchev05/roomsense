import { createRoot } from 'react-dom/client'
import { Brand } from './components/Brand'
import './styles/base.css'

createRoot(document.getElementById('root')!).render(
  <main className="grid min-h-svh place-items-center text-4xl">
    <Brand />
  </main>,
)
