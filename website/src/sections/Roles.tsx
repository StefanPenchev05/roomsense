import { Check, Eye, Info, Minus, ShieldCheck, Wrench } from 'lucide-react'
import { proposedPermissions, roles } from '../data/access'
import { access } from '../i18n/access'
import { useText } from '../i18n/locale'
import '../styles/roles.css'

const icons = { administrator: ShieldCheck, operator: Wrench, viewer: Eye }

export function Roles() {
  const { lang } = useText()
  const s = access[lang]
  return (
    <section id="roles" className="roles wrap-site outline-none" aria-labelledby="roles-title">
      <div>
        <h2 id="roles-title">{s.title}</h2>
        <p id="roles-proposal">{s.proposal}</p>
        <div className="role-list">
          {roles.map((role) => {
            const Icon = icons[role]
            return (
              <div key={role}>
                <h3>
                  <Icon aria-hidden="true" />
                  {s[role].name}
                </h3>
                <p>{s[role].description}</p>
              </div>
            )
          })}
        </div>
      </div>
      <div className="role-matrix">
        <table aria-describedby="roles-proposal roles-alerts">
          <caption className="sr-only">{s.caption}</caption>
          <thead>
            <tr>
              <th scope="col">{s.permission}</th>
              {roles.map((role) => (
                <th scope="col" key={role} aria-label={s[role].name}>
                  {role === 'administrator' ? (
                    <>
                      <span className="role-full">{s[role].name}</span>
                      <abbr className="role-short" title={s[role].name}>
                        {s.shortAdmin}
                      </abbr>
                    </>
                  ) : (
                    s[role].name
                  )}
                </th>
              ))}
            </tr>
          </thead>
          {proposedPermissions.map((group) => (
            <tbody key={group.actions[0]}>
              {group.actions.map((action) => (
                <tr key={action}>
                  <th scope="row">{s.actions[action]}</th>
                  {roles.map((role) => {
                    const allowed = group.roles.some((member) => member === role)
                    return (
                      <td key={role}>
                        {allowed ? (
                          <Check aria-hidden="true" />
                        ) : (
                          <Minus className="excluded" aria-hidden="true" />
                        )}
                        <span className="sr-only">{allowed ? s.allowed : s.denied}</span>
                      </td>
                    )
                  })}
                </tr>
              ))}
            </tbody>
          ))}
        </table>
        <p id="roles-alerts">
          <Info size={17} aria-hidden="true" />
          {s.personal}
        </p>
      </div>
    </section>
  )
}
