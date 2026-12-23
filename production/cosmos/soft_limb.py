"""Shading of the four concentric atmosphere layers in the local views."""
import math
def soften(key,o):
    t=o.data.materials[0].node_tree
    new=t.nodes.new
    link=t.links.new
    g=next(q for q in t.nodes if q.type=='NEW_GEOMETRY')
    emission=next(q for q in t.nodes if q.type=='EMISSION')
    op=emission.inputs['Strength'].links[0].from_socket
    outgoing=[l.to_socket for l in op.links]
    assert len(outgoing)==2,(key,len(outgoing))
    frame=new('NodeFrame');frame.label='Изнутри   /   плавная граница атмосферы'
    frame.use_custom_color=True;frame.color=(.075,.155,.23);frame.location=(-1770,-1480)
    def item(typ,name,x,y,width=155):
        a=new('ShaderNode'+typ);a.label=name;a.parent=frame;a.location=(x,y);a.width=width
        return a
    def connect(n,p,v):
        if isinstance(v,(float,int)):n.inputs[p].default_value=v
        else:link(v,n.inputs[p])
    def mathnode(op,x,y,label,a,b=None):
        m=item('Math',label,x,y);m.operation=op
        connect(m,0,a)
        if b is not None: connect(m,1,b)
        return m.outputs[0]
    def ramp(a,lo,hi,x,y,label,to0=0.,to1=1.):
        n=item('MapRange',label,x,y,185);n.interpolation_type='SMOOTHERSTEP';n.clamp=True
        for i,b in enumerate((a,lo,hi,to0,to1)):connect(n,i,b)
        return n.outputs[0]
    dist=item('CameraData','Расстояние до камеры',0,0,180).outputs['View Distance']
    dot=item('VectorMath','Касательная',0,-200);dot.operation='DOT_PRODUCT'
    link(g.outputs['Incoming'],dot.inputs[1])
    inc=mathnode('ABSOLUTE',188,-270,'Угол к лучу',dot.outputs['Value'])
    # Project the changing relief, softening both the near face and the outer rim.
    lo,hi=1.12,3.28
    # Averaged normals of the true high-altitude surface, with no stepped facets
    attr=item('Attribute','Наклон оболочки',-238,-222,205);attr.attribute_name='sky_support'
    mesh=o.data
    if not mesh.attributes.get(attr.attribute_name):
        from array import array
        arr=array('f',[0])*(3*len(mesh.vertices))
        mesh.vertices.foreach_get('normal',arr)
        mesh.attributes.new(attr.attribute_name,'FLOAT_VECTOR','POINT').data.foreach_set('vector',arr)
    unit=item('VectorMath','Нормаль',-10,-442);unit.operation='NORMALIZE'
    link(attr.outputs['Vector'],unit.inputs[0]);link(unit.outputs[0],dot.inputs[0])
    body=ramp(dist,lo if key=='air' else 0.78,hi if key=='air' else 2.64,410,85,'Толща воздуха')
    edge=ramp(inc,.030 if key=='air' else .014, .158 if key=='air' else .121,410,-235,'Просвет на краю')
    a=mathnode('MULTIPLY',625,-45,'Ближний слой',body,edge)
    eye=item('VectorTransform','Камера в мире',0,410,184);eye.vector_type='POINT'
    eye.convert_from='CAMERA';eye.convert_to='WORLD';eye.inputs[0].default_value=(0,0,0)
    norm=item('VectorMath','Полуоси Эллипса',210,410,172);norm.operation='MULTIPLY'
    link(eye.outputs[0],norm.inputs[0]);norm.inputs[1].default_value=(1/6,1/math.sqrt(27),0.)
    radius=item('VectorMath','Положение камеры',410,410,180);radius.operation='LENGTH'
    link(norm.outputs[0],radius.inputs[0])
    far=ramp(radius.outputs['Value'],.67,.83,620,410,'С поверхности')
    mix=item('Mix','С орбиты и с берега',834,160,178);mix.data_type='FLOAT'
    connect(mix,0,far);connect(mix,2,1.);connect(mix,3,a)
    strength=mix.outputs[0]
    adjusted=mathnode('MULTIPLY',1020,60,'Плотность',op,strength)
    for pin in outgoing:link(adjusted,pin)
    assert all(l.is_valid for l in t.links)
    return frame
