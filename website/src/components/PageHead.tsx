export function PageHead({ title, intro }: { title: string; intro: string }) {
  return (
    <div className="page-head">
      <div className="wrap-site">
        <h1>{title}</h1>
        <p className="lead">{intro}</p>
      </div>
    </div>
  )
}
