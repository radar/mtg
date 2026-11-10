# frozen_string_literal: true

require "spec_helper"

RSpec.describe "This ability costs {4}{B} less to activate if you've drawn three or more cards this turn." do
  include_context "two player game"

  let(:text) do
    "Parsed Thirst Spirit {2}{B}\nCreature — Spirit\n{4}{B}: Each opponent loses 2 life and you gain 2 life. This ability costs {4}{B} less to activate if you've drawn three or more cards this turn. Activate only once each turn.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedThirstSpirit)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    7.times { p1.library.add(Card("Grizzly Bears", owner: p1)) }
  end

  let!(:spirit) { ResolvePermanent("Parsed Thirst Spirit", owner: p1) }

  def ability = spirit.activated_abilities.first

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  # The draw step already drew one card this turn.
  it "costs {4}{B} until three cards are drawn this turn" do
    expect(ability.costs.first.cost).to include(generic: 4, black: 1)
    p1.draw!
    game.settle!
    expect(ability.costs.first.cost).to include(generic: 4, black: 1)
  end

  it "costs nothing once three cards were drawn this turn" do
    2.times { p1.draw! }
    game.settle!
    expect(ability.costs.first).to be_zero

    p2_life = p2.life
    p1_life = p1.life
    p1.activate_ability(ability: ability)
    game.stack.resolve!
    expect(p2.life).to eq(p2_life - 2)
    expect(p1.life).to eq(p1_life + 2)
  end
end
