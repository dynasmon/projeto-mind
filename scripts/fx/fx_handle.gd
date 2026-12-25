class_name FxHandle
extends RefCounted
## Um efeito em cena: o no' emprestado da reserva, o tempo de vida e as partes que acabam junto com ele.

var kind := ""
var node: Node3D
var t := 0.0
var dur := 1.0
var fn := Callable()                      ## fn(handle, k de 0 a 1) a cada quadro
var hold := false                         ## espera SpellFx.release() em vez de acabar sozinho
var alive := true
var parts: Array = []
var data := {}
