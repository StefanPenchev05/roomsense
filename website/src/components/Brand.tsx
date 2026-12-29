export const asset = (name: string) => import.meta.env.BASE_URL + name
export function Brand() {
  return (
    <span className="inline-flex items-center gap-[.35em] font-semibold tracking-[-.045em]">
      <img src={asset('mark.svg')} width="36" height="36" alt="" className="size-[1.55em]" />
      RoomSense
    </span>
  )
}
