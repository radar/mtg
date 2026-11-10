# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile the top three cards of your library. You may cast instant and sorcery spells from among them this turn without paying their mana costs." do
  include_context "two player game"

  let(:text) do
    "Parsed Free Caster {1}{R}\nSorcery\n" \
      "Exile the top three cards of your library. You may cast instant and sorcery spells from among them this turn without paying their mana costs.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFreeCaster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:bolt) { Card("Lightning Bolt", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }
  let(:island) { Card("Island", owner: p1) }
  let(:spell) { Card("Parsed Free Caster", owner: p1) }

  def cast_it
    p1.library.add(island)
    p1.library.add(bears)
    p1.library.add(bolt)
    p1.hand.add(spell)
    p1.add_mana(red: 2)
    p1.cast(card: spell) { |a| a.pay_mana(generic: { red: 1 }, red: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top three cards" do
    cast_it

    expect(game.exile.cards.map(&:name)).to contain_exactly("Lightning Bolt", "Grizzly Bears", "Island")
  end

  it "lets you cast the instant for free" do
    cast_it
    action = cast_action(player: p1, card: bolt)
    action.targeting(p2)
    game.take_action(action)
    game.stack.resolve!

    expect(p2.life).to eq(17)
  end

  it "does not let you cast a creature of another type" do
    cast_it

    expect { p1.cast(card: bears) }.to raise_error(Magic::IllegalAction)
  end
end
