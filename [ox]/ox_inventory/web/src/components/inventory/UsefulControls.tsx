import { Locale } from '../../store/locale';
import React from 'react';
import { FloatingFocusManager, FloatingOverlay, FloatingPortal, useDismiss, useFloating, useInteractions, useTransitionStyles, } from '@floating-ui/react';
interface Props {
    infoVisible: boolean;
    setInfoVisible: React.Dispatch<React.SetStateAction<boolean>>;
}
const UsefulControls: React.FC<Props> = ({ infoVisible, setInfoVisible }) => {
    const { refs, context } = useFloating({
        open: infoVisible,
        onOpenChange: setInfoVisible,
    });
    const dismiss = useDismiss(context, {
        outsidePressEvent: 'mousedown',
    });
    const { isMounted, styles } = useTransitionStyles(context);
    const { getFloatingProps } = useInteractions([dismiss]);
    return (<>
      {isMounted && (<FloatingPortal>
          <FloatingOverlay lockScroll className="useful-controls-dialog-overlay" data-open={infoVisible} style={styles}>
            <FloatingFocusManager context={context}>
              <div ref={refs.setFloating} {...getFloatingProps()} className="useful-controls-dialog" style={styles}>
                <div className="useful-controls-dialog-header">
                  <h2 className="useful-controls-title">{Locale.ui_usefulcontrols || 'Genveje'}</h2>
                  <button className="useful-controls-close" aria-label={Locale.ui_close || 'Luk'} onClick={() => setInfoVisible(false)}>×</button>
                </div>
                <div className="useful-controls-content">
                  {[
                ['Højreklik', Locale.ui_rmb || 'Åbn menuen for en ting'],
                ['Alt + klik', Locale.ui_alt_lmb || 'Brug tingen'],
                ['Ctrl + klik', Locale.ui_ctrl_lmb || 'Flyt hele stakken'],
                ['Shift + træk', Locale.ui_shift_drag || 'Træk halvdelen af stakken'],
                ['Ctrl + Shift + klik', Locale.ui_ctrl_shift_lmb || 'Flyt halvdelen af stakken'],
            ].map(([key, label]) => (<div className="control-row" key={key}>
                      <span className="control-row-label">{label}</span>
                      <kbd>{key}</kbd>
                    </div>))}
                </div>
              </div>
            </FloatingFocusManager>
          </FloatingOverlay>
        </FloatingPortal>)}
    </>);
};
export default UsefulControls;
