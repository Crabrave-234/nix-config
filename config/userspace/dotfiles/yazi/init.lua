local orig_style = Entity.style
function Entity:style()
	local style = orig_style(self)
	if self._file.is_hovered then
		return style:bold()
	end
	return style
end
