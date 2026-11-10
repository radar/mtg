# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}: Add {C}. Spend this mana only to cast a colorless spell or to activate an ability.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Sage Of Nothing {2}{U}\nCreature — Eldrazi\n" \
      "{T}: Add {C}. Spend this mana only to cast a colorless spell or to activate an ability.\n0/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSageOfNothing)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:sage) { ResolvePermanent("Parsed Sage Of Nothing", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "taps for restricted colorless mana" do
    p1.activate_ability(ability: sage.activated_abilities.first)

    expect(sage).to be_tapped
    expect(p1.restricted_mana.map(&:color)).to eq([:colorless])
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "pays for a colorless spell but not a colored one" do
    p1.activate_ability(ability: sage.activated_abilities.first)
    bears = Card("Grizzly Bears", owner: p1).tap { p1.hand.add(_1) }
    action = Magic::Actions::Cast.new(card: bears, player: p1, game: game)

    expect(action.mana_cost.can_pay?(p1)).to eq(false)

    ring = Card("Sol Ring", owner: p1).tap { p1.hand.add(_1) }
    p1.cast(card: ring) { |a| a.pay_mana(generic: { colorless: 1 }) }
    expect(p1.restricted_mana).to be_empty
  end
end
