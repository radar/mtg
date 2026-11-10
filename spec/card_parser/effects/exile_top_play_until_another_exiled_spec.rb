# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{T}, Pay {E}{E}: Exile the top card of your library. You may play it until you exile another card with ~." do
  include_context "two player game"

  let(:text) do
    "Parsed Odd Amulet {1}{R}\nArtifact\n" \
      "{T}, Pay {E}{E}: Exile the top card of your library. You may play it until you exile another card with ~.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedOddAmulet)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:amulet) { ResolvePermanent("Parsed Odd Amulet", owner: p1) }

  def put_on_top(name) = Card(name).tap { p1.library.add(_1) }

  def activate
    p1.add_counter("energy", amount: 2)
    amulet.untap!
    p1.activate_ability(ability: amulet.activated_abilities.first)
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top card, which you may play, and pays the energy" do
    bolt = put_on_top("Lightning Bolt")
    activate

    expect(game.exile.cards).to include(bolt)
    expect(game.play_permissions.permits?(bolt, p1)).to be(true)
    expect(p1.energy).to eq(0)
  end

  it "ends the permission for the previous card when another is exiled" do
    first = put_on_top("Lightning Bolt")
    activate
    second = put_on_top("Shock")
    activate

    expect(game.play_permissions.permits?(first, p1)).to be(false)
    expect(game.play_permissions.permits?(second, p1)).to be(true)
  end
end
