# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{4}, {T}, Sacrifice ~: Each opponent loses life equal to the number of soul counters on ~.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Soul Amulet {2}\nArtifact\n{1}, {T}, Sacrifice a creature: Draw a card and put a soul counter on this artifact. Activate only as a sorcery.\n{4}, {T}, Sacrifice this artifact: Each opponent loses life equal to the number of soul counters on this artifact.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSoulAmulet)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:amulet) { ResolvePermanent("Parsed Soul Amulet", owner: p1) }

  def drain
    p1.add_mana(red: 4)
    p1.activate_ability(ability: amulet.activated_abilities.last) { _1.pay_mana(generic: { red: 4 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes each opponent lose life equal to its soul counters, and is sacrificed" do
    amulet.add_counter(Magic::Counters::Soul, amount: 3)
    game.settle!

    expect { drain }.to change { p2.life }.by(-3)
    expect(p1.life).to eq(20)
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Soul Amulet")
  end

  it "drains nothing with no soul counters" do
    expect { drain }.not_to change { p2.life }
  end
end
